CONFIG_MT7601U=m
obj-$(CONFIG_MT7601U) += mt7601u.o

mt7601u-objs := \
	init.o main.o mcu.o trace.o dma.o core.o phy.o mac.o util.o \
	debugfs.o tx.o eeprom.o usb.o

ccflags-y += -I$(src)
