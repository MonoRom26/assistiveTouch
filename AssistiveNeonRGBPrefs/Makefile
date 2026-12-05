THEOS ?= $(HOME)/theos
TARGET := iphone:clang:14.5:14.0
ARCHS := arm64 arm64e

include $(THEOS)/makefiles/common.mk

BUNDLE_NAME = AssistiveNeonRGBPrefs

AssistiveNeonRGBPrefs_FILES = ANRRootListController.m
AssistiveNeonRGBPrefs_FRAMEWORKS = UIKit
AssistiveNeonRGBPrefs_PRIVATE_FRAMEWORKS = Preferences
AssistiveNeonRGBPrefs_INSTALL_PATH = /Library/PreferenceBundles
AssistiveNeonRGBPrefs_CFLAGS = -fobjc-arc

include $(THEOS_MAKE_PATH)/bundle.mk
