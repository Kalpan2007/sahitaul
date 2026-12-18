"""Generate synthetic 7-segment dataset, train a lightweight CNN, and export to TFLite.

Matches the tensor contract in lib/vision/ocr_inference.dart:
- Input tensor:  float32, shape (1, 64, 64, 1), NHWC normalized to [0.0, 1.0]
- Output tensor: float32, shape (1, 11), softmax probabilities for ["0".."9", "."]
"""

from __future__ import annotations

import os
from pathlib import Path
import cv2
import numpy as np
import tensorflow as tf
from tensorflow.python.framework.convert_to_constants import (
    convert_variables_to_constants_v2,
)

LABELS = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "."]

# Standard 7-segment bitmask: (a, b, c, d, e, f, g)
#   -a-
#  |   |
#  f   b
#  |   |
#   -g-
#  |   |
#  e   c
#  |   |
#   -d-
SEGMENT_MAP: dict[str, tuple[int, int, int, int, int, int, int]] = {
    "0": (1, 1, 1, 1, 1, 1, 0),
    "1": (0, 1, 1, 0, 0, 0, 0),
    "2": (1, 1, 0, 1, 1, 0, 1),
    "3": (1, 1, 1, 1, 0, 0, 1),
    "4": (0, 1, 1, 0, 0, 1, 1),
    "5": (1, 0, 1, 1, 0, 1, 1),
    "6": (1, 0, 1, 1, 1, 1, 1),
    "7": (1, 1, 1, 0, 0, 0, 0),
    "8": (1, 1, 1, 1, 1, 1, 1),
    "9": (1, 1, 1, 1, 0, 1, 1),
}


def render_seven_segment_sample(
    label: str,
    rng: np.random.Generator,
    img_size: int = 64,
) -> np.ndarray:
    """Render a single 64x64 grayscale [0, 1] synthetic 7-segment character."""
    bg_val = float(rng.uniform(0.0, 0.15))
    fg_val = float(rng.uniform(0.75, 1.0))
    img = np.full((img_size, img_size), bg_val, dtype=np.float32)

    if label == ".":
        # Decimal point in lower region (either bottom-center or bottom-right)
        cx = int(rng.integers(24, 48))
        cy = int(rng.integers(46, 56))
        radius = int(rng.integers(4, 8))
        cv2.circle(img, (cx, cy), radius, fg_val, thickness=-1)
    else:
        segs = SEGMENT_MAP[label]
        pad_x = int(rng.integers(10, 18))
        pad_y = int(rng.integers(6, 12))
        x0, x1 = pad_x, img_size - pad_x
        y0, y1 = pad_y, img_size - pad_y
        ym = (y0 + y1) // 2
        thickness = int(rng.integers(4, 8))
        gap = max(1, thickness // 3)

        coords = [
            ((x0 + gap, y0), (x1 - gap, y0)),          # a: top
            ((x1, y0 + gap), (x1, ym - gap)),          # b: top-right
            ((x1, ym + gap), (x1, y1 - gap)),          # c: bottom-right
            ((x0 + gap, y1), (x1 - gap, y1)),          # d: bottom
            ((x0, ym + gap), (x0, y1 - gap)),          # e: bottom-left
            ((x0, y0 + gap), (x0, ym - gap)),          # f: top-left
            ((x0 + gap, ym), (x1 - gap, ym)),          # g: middle
        ]
        for active, (p1, p2) in zip(segs, coords):
            if active:
                cv2.line(img, p1, p2, fg_val, thickness=thickness, lineType=cv2.LINE_AA)

    # Slight geometric jitter (shift, scale, rotation)
    angle = float(rng.uniform(-6.0, 6.0))
    scale = float(rng.uniform(0.88, 1.08))
    tx = float(rng.uniform(-3.0, 3.0))
    ty = float(rng.uniform(-3.0, 3.0))
    mat = cv2.getRotationMatrix2D((img_size / 2, img_size / 2), angle, scale)
    mat[0, 2] += tx
    mat[1, 2] += ty
    img = cv2.warpAffine(
        img,
        mat,
        (img_size, img_size),
        flags=cv2.INTER_LINEAR,
        borderMode=cv2.BORDER_CONSTANT,
        borderValue=bg_val,
    )

    # Optional mild blur + Gaussian noise
    if rng.random() < 0.5:
        k = int(rng.choice([3, 5]))
        img = cv2.GaussianBlur(img, (k, k), sigmaX=float(rng.uniform(0.4, 1.1)))
    noise = rng.normal(0.0, float(rng.uniform(0.01, 0.04)), size=img.shape).astype(np.float32)
    img = np.clip(img + noise, 0.0, 1.0)
    return img[..., np.newaxis]


def build_dataset(samples_per_class: int = 450, seed: int = 42) -> tuple[np.ndarray, np.ndarray]:
    rng = np.random.default_rng(seed)
    xs, ys = [], []
    for cls_idx, label in enumerate(LABELS):
        for _ in range(samples_per_class):
            xs.append(render_seven_segment_sample(label, rng))
            ys.append(cls_idx)
    x = np.stack(xs, axis=0).astype(np.float32)
    y = np.array(ys, dtype=np.int32)
    perm = rng.permutation(len(x))
    return x[perm], y[perm]


def build_model() -> tf.keras.Model:
    inputs = tf.keras.Input(shape=(64, 64, 1), dtype=tf.float32, name="input_image")
    x = tf.keras.layers.Conv2D(16, 3, padding="same", activation="relu")(inputs)
    x = tf.keras.layers.MaxPooling2D(2)(x)

    x = tf.keras.layers.Conv2D(24, 3, padding="same", activation="relu")(x)
    x = tf.keras.layers.MaxPooling2D(2)(x)

    x = tf.keras.layers.Conv2D(32, 3, padding="same", activation="relu")(x)
    x = tf.keras.layers.MaxPooling2D(2)(x)

    x = tf.keras.layers.Flatten()(x)
    x = tf.keras.layers.Dense(64, activation="relu")(x)
    x = tf.keras.layers.Dropout(0.2)(x)
    outputs = tf.keras.layers.Dense(len(LABELS), activation="softmax", name="probabilities")(x)
    return tf.keras.Model(inputs=inputs, outputs=outputs, name="seven_segment_cnn")


def main() -> None:
    os.environ.setdefault("TF_CPP_MIN_LOG_LEVEL", "2")
    tf.keras.utils.set_random_seed(42)

    repo_root = Path(__file__).resolve().parent.parent
    out_dir = repo_root / "assets" / "models"
    out_dir.mkdir(parents=True, exist_ok=True)
    tflite_path = out_dir / "seven_segment.tflite"
    labels_path = out_dir / "labels.txt"

    print("Generating synthetic 7-segment dataset...")
    x, y = build_dataset(samples_per_class=450, seed=42)
    split = int(0.85 * len(x))
    x_train, y_train = x[:split], y[:split]
    x_val, y_val = x[split:], y[split:]

    model = build_model()
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )

    print("Training 7-segment CNN...")
    model.fit(
        x_train,
        y_train,
        validation_data=(x_val, y_val),
        epochs=12,
        batch_size=64,
        verbose=2,
    )

    val_loss, val_acc = model.evaluate(x_val, y_val, verbose=0)
    print(f"Validation accuracy: {val_acc:.4f}, loss: {val_loss:.4f}")

    # Freeze variables to constants before TFLite conversion (avoids Keras 3 ReadVariableOp bug in TF 2.16)
    @tf.function(input_signature=[tf.TensorSpec([1, 64, 64, 1], tf.float32, name="input_image")])
    def serving_fn(x_in: tf.Tensor) -> tf.Tensor:
        return model(x_in, training=False)

    concrete_fn = serving_fn.get_concrete_function()
    frozen_fn = convert_variables_to_constants_v2(concrete_fn)
    converter = tf.lite.TFLiteConverter.from_concrete_functions([frozen_fn])
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_model = converter.convert()
    tflite_path.write_bytes(tflite_model)
    print(f"Wrote {tflite_path} ({len(tflite_model):,} bytes)")

    labels_path.write_text("\n".join(LABELS) + "\n", encoding="utf-8")
    print(f"Wrote {labels_path} ({len(LABELS)} labels)")

    # Verify with tf.lite.Interpreter
    interpreter = tf.lite.Interpreter(model_path=str(tflite_path))
    interpreter.allocate_tensors()
    in_details = interpreter.get_input_details()[0]
    out_details = interpreter.get_output_details()[0]
    print(f"TFLite input:  shape={in_details['shape'].tolist()}, dtype={in_details['dtype']}")
    print(f"TFLite output: shape={out_details['shape'].tolist()}, dtype={out_details['dtype']}")

    # Dummy forward pass + sanity check on one validation sample
    dummy = np.zeros((1, 64, 64, 1), dtype=np.float32)
    interpreter.set_tensor(in_details["index"], dummy)
    interpreter.invoke()
    dummy_out = interpreter.get_tensor(out_details["index"])
    assert dummy_out.shape == (1, 11), f"Unexpected output shape: {dummy_out.shape}"

    sample = x_val[0:1]
    interpreter.set_tensor(in_details["index"], sample)
    interpreter.invoke()
    sample_out = interpreter.get_tensor(out_details["index"])
    pred_idx = int(np.argmax(sample_out[0]))
    print(
        f"Dummy pass OK (sum={dummy_out.sum():.4f}); "
        f"sample true='{LABELS[int(y_val[0])]}', pred='{LABELS[pred_idx]}'"
    )


if __name__ == "__main__":
    main()
