# Verification of f3c6acab

The candidate was reconstructed from Review's parcel on its declared seed. It retains the verified Flight-hx dfbafe0a and Flight 524eb196 source pins and adds the SDL gamepad-vanished patch to the desktop build. See the [tested tree and patch hash](tested-tree.txt).

Review supplied the [exact 27-class selector](regression-selector.txt). It adds ApplicationBackgroundTest, UserDirectoryTest, WindowDisplayTest, and GamepadTest to the 23 classes in the candidate README. Review also authorized the xdotool driver under LC_ALL=C for this run. The locale change makes SDL's window title discoverable to xdotool and allows the driver to send the motion events.
