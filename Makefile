# Makefile for PCIe AXI RAM EP Verilated simulation.
# This Makefile compiles the sources to create a Verilated PCIe RTL simulation executable.

COSIM_PATH := $(abspath $(patsubst %/,%,$(dir $(lastword $(MAKEFILE_LIST)))))
LIBVFIO_PATH = $(COSIM_PATH)/third_party/lib/libvfio-user
OPEN_PCIE_PATH = $(COSIM_PATH)/third_party/hw/openPCIE
OPEN_PCIE_EP_PATH = $(OPEN_PCIE_PATH)/2.amd-rtl-with-Vivado-build/1.EP.amd/src

BUILD_DIR = build

TARGET = pcie_sim
VERILATOR = verilator
NUM_THREADS = 4
TOP_MODULE = sim
ENABLE_TEST ?= $(if $(filter test,$(MAKECMDGOALS)),1,0)
ENABLE_TRACE ?= $(if $(filter trace,$(MAKECMDGOALS)),1,0)
ENABLE_DEBUG ?= $(if $(filter debug,$(MAKECMDGOALS)),1,0)
WAVEFORM_NAME ?= pcie_cosim
# SW Log Level (0-50): 0=NONE, 10=CRITICAL, 20=ERROR, 30=WARNING, 40=INFO, 50=DEBUG
LOG_LEVEL = 40
ENABLE_SW_LOGS = 1
ENABLE_HW_LOGS = 1
ENABLE_PKT_LOGS = 0
ENABLE_WAIT_LIMIT = 1 # Use 1 to enable a wait limit for the PCIe Sim's communication channel establishment
ENABLE_PCI_INT_TEST = 1 # Use 1 to enable PCIe interrupt test in the simulation

# --- HDL Sources ---
HDL_SOURCES = \
	$(OPEN_PCIE_EP_PATH)/PIO_RX_ENGINE.v \
	$(OPEN_PCIE_EP_PATH)/PIO_TX_ENGINE.v \
	$(COSIM_PATH)/src/hdl/axi_ram.v \
	$(COSIM_PATH)/src/hdl/sim_top.sv

# --- C++ Sources ---
CPP_SOURCES = \
	$(COSIM_PATH)/src/bridge/pcie_cosim_bridge.cpp \
	$(COSIM_PATH)/src/bridge/pcie_cosim_vfio_if.cpp \
	$(COSIM_PATH)/src/bridge/pcie_cosim_if.cpp \
	$(COSIM_PATH)/common/src/pcie_cosim_infra.cpp \
	$(COSIM_PATH)/common/src/socket_channel.cpp

COSIM_CPP_SOURCES= \
	$(COSIM_PATH)/src/sim/pcie_cosim.cpp

TEST_CPP_SOURCES = \
	$(COSIM_PATH)/src/sim/pcie_cosim_test_driver.cpp

INC_FLAGS = \
	-I$(COSIM_PATH) \
	-I$(COSIM_PATH)/src/bridge \
	-I$(COSIM_PATH)/common/include \
	-I$(LIBVFIO_PATH)/lib \
	-I$(LIBVFIO_PATH)/include \

# HEFLAGS - Hardware Enable Flags
# SEFLAGS - Software Enable Flags
# NFLAGS - Normal Flags
# DFLAGS - Debug Flags
# VFLAGS - Verilation Flags
# OFLAGS - Optimization Flags
# CFLAGS - Compilation Flags
# LDFLAGS - Linker Flags
HEFLAGS = -DENABLE_LOGS=$(ENABLE_HW_LOGS)
SEFLAGS = -DENABLE_SW_LOGS=$(ENABLE_SW_LOGS) -DLOG_LEVEL=$(LOG_LEVEL) -DENABLE_WAIT_LIMIT=$(ENABLE_WAIT_LIMIT) -DENABLE_PKT_LOGS=$(ENABLE_PKT_LOGS) -DENABLE_PCI_INT_TEST=$(ENABLE_PCI_INT_TEST)
NFLAGS = -Wno-WIDTHTRUNC -Wno-WIDTHEXPAND -Wno-CASEX -Wno-COMBDLY -Wno-UNOPTFLAT --no-timing -Wno-fatal
DFLAGS = --converge-limit 2000 --x-assign unique --x-initial unique -DVL_DEBUG
OFLAGS ?= $(if $(filter 1,$(ENABLE_DEBUG)),-g -O0,-O3)
VFLAGS = $(strip -I$(OPEN_PCIE_EP_PATH) $(NFLAGS) $(HEFLAGS))
CFLAGS = $(strip -fPIC -fcoroutines $(OFLAGS) $(INC_FLAGS) $(SEFLAGS))
LDFLAGS = -lrt -lpthread
LDFLAGS += -L$(LIBVFIO_PATH)/build/lib -Wl,-rpath,$(LIBVFIO_PATH)/build/lib -lvfio-user

ifeq ($(ENABLE_TRACE),1)
    VFLAGS += --trace
    CFLAGS += -DENABLE_TRACE=1 -DWAVEFORM_NAME=$(WAVEFORM_NAME)
endif

ifeq ($(ENABLE_TEST),1)
    CPP_SOURCES += $(TEST_CPP_SOURCES)
    CFLAGS += -DENABLE_TEST=1
endif

TARGET_PATH := $(BUILD_DIR)/$(TARGET)
BUILD_FLAGS_FILE := $(BUILD_DIR)/.build_flags
CUR_BUILD_FLAGS := TRACE=$(ENABLE_TRACE) TEST=$(ENABLE_TEST) DEBUG=$(ENABLE_DEBUG) WAVE=$(WAVEFORM_NAME)
OLD_BUILD_FLAGS := $(shell cat $(BUILD_FLAGS_FILE) 2>/dev/null)

ifneq ($(CUR_BUILD_FLAGS),$(OLD_BUILD_FLAGS))
.PHONY: $(TARGET_PATH)
endif

all: $(TARGET_PATH)

debug trace: $(TARGET_PATH)
	@:

test: $(TARGET_PATH)
	@echo "Running PCIe Simulation Test..."
	@./$(TARGET_PATH) -v

$(TARGET_PATH): $(HDL_SOURCES) $(CPP_SOURCES) $(COSIM_CPP_SOURCES)
ifneq ($(CUR_BUILD_FLAGS),$(OLD_BUILD_FLAGS))
	@$(MAKE) clean
endif
	$(VERILATOR) -cc --exe -j 24 \
		--top-module $(TOP_MODULE) \
		$(HDL_SOURCES) \
		$(CPP_SOURCES) \
		$(COSIM_CPP_SOURCES) \
		$(INC_FLAGS) \
		--threads $(NUM_THREADS) \
		--Mdir $(BUILD_DIR) \
		$(VFLAGS) \
		-CFLAGS "$(CFLAGS)" \
		-LDFLAGS "$(strip $(LDFLAGS))" \
		-o $(TARGET) \
		--build 2>&1 | tr -s ' '
	@echo "$(CUR_BUILD_FLAGS)" > $(BUILD_FLAGS_FILE)

wave:
	gtkwave sim_waveform.gtkw &

clean:
	@echo "Cleaning build artifacts..."
	@rm -rf $(BUILD_DIR)
	@rm -f /tmp/vfio-pcie.sock
	@rm -f /tmp/pcie-cosim*.sock

.PHONY: all trace clean wave debug