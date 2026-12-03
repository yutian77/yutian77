# DB2 Pro*C 构建脚本
# 依赖：DB2 客户端已安装，且 db2 命令可用
DB2DIR  ?= /opt/ibm/db2/V11.5
CC      ?= gcc
CFLAGS  ?= -O2 -Wall
CPPFLAGS = -I$(DB2DIR)/include
LDFLAGS  = -L$(DB2DIR)/lib -ldb2 -lm
TARGET   = mixcast
GEN      = mixcast.c

all: $(TARGET)

$(GEN): mixcast.sqc mixcast_model.h mixcast_model.c
	db2 prep mixcast.sqc bindfile
	-db2 bind mixcast.bnd

$(TARGET): $(GEN) mixcast_model.c mixcast_model.h
	$(CC) $(CFLAGS) $(CPPFLAGS) -o $(TARGET) $(GEN) mixcast_model.c $(LDFLAGS)

clean:
	rm -f $(GEN) $(TARGET) mixcast.bnd

.PHONY: all clean
