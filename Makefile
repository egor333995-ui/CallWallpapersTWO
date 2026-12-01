THEOS_PACKAGE_SCHEME = rootless
TARGET := iphone:clang:latest:15.0

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = CallBG

CallBG_FILES = Tweak.x
CallBG_CFLAGS = -fobjc-arc
CallBG_FRAMEWORKS = UIKit Contacts ContactsUI PhotosUI

include $(THEOS_MAKE_PATH)/tweak.mk
