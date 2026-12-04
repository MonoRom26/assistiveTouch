THEOS ?= $(HOME)/theos
TARGET := iphone:clang:latest:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

TWEAK_NAME = AssistiveNeonRGB

AssistiveNeonRGB_FILES = Tweak.x
AssistiveNeonRGB_CFLAGS = -fobjc-arc -Wno-deprecated-declarations
AssistiveNeonRGB_FRAMEWORKS = UIKit QuartzCore CoreGraphics

include $(THEOS_MAKE_PATH)/tweak.mk
