# Bundled detector

`ssd_mobilenet_v1_1_metadata.tflite` is the COCO SSD MobileNet v1 object
detector (300x300, uint8 input, TFLite detection post-process with NMS) that
already ships with the OpenBot Android app in this repository:
`demos/03-robot-app/2-app/android/app/src/main/assets/models/`.

The model comes from TensorFlow's object-detection model collection and is
distributed under the Apache License 2.0. The app maps all 80 COCO classes
from the model's embedded 90-slot labelmap (preserving the 10 unused slots).
