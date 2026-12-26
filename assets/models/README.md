# Model Files

## currency_model.tflite (NOT included — must be obtained separately)

### Required model details
- **Task**: Indian banknote denomination classification
- **Input**: [1, 224, 224, 3] float32 tensor, pixel values normalized to [0, 1]
- **Output**: [1, 6] softmax scores for 6 denomination classes
- **Labels** (in order): ₹10, ₹20, ₹50, ₹100, ₹200, ₹500

### How to obtain / train
1. Collect or source Indian banknote images (minimum 200 per class)
2. Train a MobileNetV2 classifier using TensorFlow:
   ```python
   # Example training outline
   import tensorflow as tf
   base = tf.keras.applications.MobileNetV2(input_shape=(224,224,3), include_top=False, weights='imagenet')
   model = tf.keras.Sequential([base, tf.keras.layers.GlobalAveragePooling2D(), tf.keras.layers.Dense(6, activation='softmax')])
   model.compile(optimizer='adam', loss='categorical_crossentropy', metrics=['accuracy'])
   # Train with your dataset
   ```
3. Convert to TFLite:
   ```python
   converter = tf.lite.TFLiteConverter.from_keras_model(model)
   tflite_model = converter.convert()
   with open('currency_model.tflite', 'wb') as f:
       f.write(tflite_model)
   ```
4. Place the resulting `currency_model.tflite` in this directory.
5. Create `currency_labels.txt` with one label per line:
   ```
   ₹10
   ₹20
   ₹50
   ₹100
   ₹200
   ₹500
   ```
6. Enable the TFLite inference block in `lib/services/currency_recognition_service.dart`.

### Fallback
When the model file is absent, currency recognition falls back to OCR-based
denomination text extraction. This is less reliable than a trained classifier.

## Object detection
ML Kit's default base object detector is used (no separate model file needed).
It uses a bundled MobileNet model that downloads via ML Kit's model delivery
on first use.

## OCR
ML Kit Text Recognition (Latin script) is used. No separate model file needed.
