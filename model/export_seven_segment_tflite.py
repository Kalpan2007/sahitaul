"""Train and export a realistic, quantized 7-segment digit TFLite CNN.

Supports real-world Red/Green LED & LCD scale variations:
- Italic slant (-14 deg to +14 deg)
- LED bloom/glow (dilation + Gaussian blur) and broken segment gaps
- Indian scale variants: '1' (thin/centered/right), '6' (with/without top),
  '7' (with/without left hook), '9' (with/without bottom)
- Perspective/scale jitter and sensor noise

Outputs:
- assets/models/seven_segment.tflite  ([1, 64, 64, 1] float32 -> [1, 11] float32)
- assets/models/labels.txt              (0..9, .)
"""

import os
import cv2
import numpy as np
import tensorflow as tf

os.environ["TF_CPP_MIN_LOG_LEVEL"] = "2"

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(SCRIPT_DIR)
ASSETS_MODELS_DIR = os.path.join(ROOT_DIR, "assets", "models")
TFLITE_PATH = os.path.join(ASSETS_MODELS_DIR, "seven_segment.tflite")
LABELS_PATH = os.path.join(ASSETS_MODELS_DIR, "labels.txt")

IMG_SIZE = 64
CLASSES = ["0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "."]

# 7-segment patterns: (a, b, c, d, e, f, g)
SEGMENT_VARIANTS = {
    "0": [(1, 1, 1, 1, 1, 1, 0)],
    "1": [(0, 1, 1, 0, 0, 0, 0)],
    "2": [(1, 1, 0, 1, 1, 0, 1)],
    "3": [(1, 1, 1, 1, 0, 0, 1)],
    "4": [(0, 1, 1, 0, 0, 1, 1)],
    "5": [(1, 0, 1, 1, 0, 1, 1)],
    "6": [(1, 0, 1, 1, 1, 1, 1), (0, 0, 1, 1, 1, 1, 1)],
    "7": [(1, 1, 1, 0, 0, 0, 0), (1, 1, 1, 0, 0, 1, 0)],
    "8": [(1, 1, 1, 1, 1, 1, 1)],
    "9": [(1, 1, 1, 1, 0, 1, 1), (1, 1, 1, 0, 0, 1, 1)],
}


def draw_seven_segment(label: str, rng: np.random.Generator) -> np.ndarray:
    img = np.zeros((IMG_SIZE, IMG_SIZE), dtype=np.uint8)

    if label == ".":
        cx = int(IMG_SIZE * rng.uniform(0.42, 0.58))
        cy = int(IMG_SIZE * rng.uniform(0.75, 0.88))
        r = int(rng.integers(4, 8))
        cv2.circle(img, (cx, cy), r, 255, -1)
    else:
        variants = SEGMENT_VARIANTS[label]
        segs = variants[int(rng.integers(0, len(variants)))]

        # Digit bounding box inside 64x64
        if label == "1" and rng.random() < 0.5:
            # Right-aligned thin '1'
            x0 = int(rng.integers(26, 36))
            x1 = int(rng.integers(48, 56))
        else:
            x0 = int(rng.integers(12, 18))
            x1 = int(rng.integers(46, 53))
        y0 = int(rng.integers(6, 11))
        y1 = int(rng.integers(53, 58))
        ym = (y0 + y1) // 2
        t = int(rng.integers(4, 9))  # segment thickness
        gap = int(rng.integers(1, 4))

        def hseg(y, x_start, x_end):
            cv2.line(img, (x_start + gap, y), (x_end - gap, y), 255, t, cv2.LINE_AA)

        def vseg(x, y_start, y_end):
            cv2.line(img, (x, y_start + gap), (x, y_end - gap), 255, t, cv2.LINE_AA)

        if segs[0]:
            hseg(y0, x0, x1)  # a
        if segs[1]:
            vseg(x1, y0, ym)  # b
        if segs[2]:
            vseg(x1, ym, y1)  # c
        if segs[3]:
            hseg(y1, x0, x1)  # d
        if segs[4]:
            vseg(x0, ym, y1)  # e
        if segs[5]:
            vseg(x0, y0, ym)  # f
        if segs[6]:
            hseg(ym, x0, x1)  # g

    # Random italic slant (-0.25 to +0.25)
    shear = float(rng.uniform(-0.22, 0.22))
    rot = float(rng.uniform(-6.0, 6.0))
    center = (IMG_SIZE / 2.0, IMG_SIZE / 2.0)
    M = cv2.getRotationMatrix2D(center, rot, float(rng.uniform(0.88, 1.06)))
    M[0, 1] += shear
    M[0, 2] -= shear * IMG_SIZE / 2.0 + float(rng.uniform(-2.5, 2.5))
    M[1, 2] += float(rng.uniform(-2.5, 2.5))
    img = cv2.warpAffine(img, M, (IMG_SIZE, IMG_SIZE), flags=cv2.INTER_LINEAR)

    # LED bloom (dilate) or broken segment (erode)
    r_morph = rng.random()
    if r_morph < 0.35:
        k = int(rng.choice([3]))
        img = cv2.dilate(img, np.ones((k, k), np.uint8), iterations=1)
    elif r_morph < 0.55:
        k = int(rng.choice([2, 3]))
        img = cv2.erode(img, np.ones((k, k), np.uint8), iterations=1)

    # Gaussian blur (camera defocus / LED glow)
    if rng.random() < 0.7:
        ksize = int(rng.choice([3, 5]))
        img = cv2.GaussianBlur(img, (ksize, ksize), 0)

    # Binarize-like contrast + slight noise
    _, img = cv2.threshold(img, int(rng.integers(50, 110)), 255, cv2.THRESH_BINARY)
    if rng.random() < 0.4:
        noise = rng.normal(0, 18, (IMG_SIZE, IMG_SIZE))
        img = np.clip(img.astype(np.float32) + noise, 0, 255).astype(np.uint8)

    return img


def build_dataset(samples_per_class: int = 1200):
    rng = np.random.default_rng(42)
    xs, ys = [], []
    for cls_idx, label in enumerate(CLASSES):
        for _ in range(samples_per_class):
            xs.append(draw_seven_segment(label, rng))
            ys.append(cls_idx)
    x = np.array(xs, dtype=np.float32)[..., np.newaxis] / 255.0
    y = np.array(ys, dtype=np.int32)
    perm = rng.permutation(len(x))
    return x[perm], y[perm]


def build_model() -> tf.keras.Model:
    inputs = tf.keras.Input(shape=(IMG_SIZE, IMG_SIZE, 1), name="input_image")
    x = tf.keras.layers.Conv2D(16, 3, padding="same", activation="relu")(inputs)
    x = tf.keras.layers.MaxPooling2D(2)(x)
    x = tf.keras.layers.Conv2D(32, 3, padding="same", activation="relu")(x)
    x = tf.keras.layers.MaxPooling2D(2)(x)
    x = tf.keras.layers.Conv2D(32, 3, padding="same", activation="relu")(x)
    x = tf.keras.layers.MaxPooling2D(2)(x)
    x = tf.keras.layers.Flatten()(x)
    x = tf.keras.layers.Dense(64, activation="relu")(x)
    x = tf.keras.layers.Dropout(0.15)(x)
    outputs = tf.keras.layers.Dense(len(CLASSES), activation="softmax", name="probs")(x)
    return tf.keras.Model(inputs, outputs)


def main():
    os.makedirs(ASSETS_MODELS_DIR, exist_ok=True)
    print("Generating realistic 7-segment dataset (13,200 samples)...")
    x, y = build_dataset(1200)
    split = int(len(x) * 0.9)
    x_train, x_val = x[:split], x[split:]
    y_train, y_val = y[:split], y[split:]

    model = build_model()
    model.compile(
        optimizer=tf.keras.optimizers.Adam(learning_rate=1.2e-3),
        loss="sparse_categorical_crossentropy",
        metrics=["accuracy"],
    )
    model.fit(
        x_train,
        y_train,
        validation_data=(x_val, y_val),
        epochs=14,
        batch_size=64,
        verbose=2,
    )

    val_loss, val_acc = model.evaluate(x_val, y_val, verbose=0)
    print(f"Validation accuracy: {val_acc:.4f}, loss: {val_loss:.4f}")

    # Freeze variables before TFLite conversion (required for Keras 3 + TF 2.16)
    from tensorflow.python.framework.convert_to_constants import (
        convert_variables_to_constants_v2,
    )

    @tf.function(input_signature=[tf.TensorSpec([1, IMG_SIZE, IMG_SIZE, 1], tf.float32)])
    def serving_fn(inp):
        return model(inp, training=False)

    concrete_func = serving_fn.get_concrete_function()
    frozen_func = convert_variables_to_constants_v2(concrete_func)
    converter = tf.lite.TFLiteConverter.from_concrete_functions([frozen_func])
    converter.optimizations = [tf.lite.Optimize.DEFAULT]
    tflite_bytes = converter.convert()

    with open(TFLITE_PATH, "wb") as f:
        f.write(tflite_bytes)
    with open(LABELS_PATH, "w", encoding="utf-8") as f:
        f.write("\n".join(CLASSES) + "\n")

    print(f"Saved {TFLITE_PATH} ({len(tflite_bytes)} bytes)")

    # Verify TFLite Interpreter
    interp = tf.lite.Interpreter(model_content=tflite_bytes)
    interp.allocate_tensors()
    in_det = interp.get_input_details()[0]
    out_det = interp.get_output_details()[0]
    print(f"TFLite input: {in_det['shape']} {in_det['dtype']}")
    print(f"TFLite output: {out_det['shape']} {out_det['dtype']}")
    interp.set_tensor(in_det["index"], x_val[0:1])
    interp.invoke()
    pred = int(np.argmax(interp.get_tensor(out_det["index"])[0]))
    print(f"Sample check: true={CLASSES[y_val[0]]}, pred={CLASSES[pred]}")


if __name__ == "__main__":
    main()
