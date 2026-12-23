From: Thomas Roos <thomas@roosesweb.de>
Date: Thu, 24 Dec 2026 00:34:38 +0100
Subject: [meta-virtualization][PATCH 1/3] libkrunfw: add recipe
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261224-libkrun-v1-1-ff5e7eb5fb6d@roosesweb.de>
References: <20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de>
In-Reply-To: <20261224-libkrun-v1-0-ff5e7eb5fb6d@roosesweb.de>
To: meta-virtualization@lists.yoctoproject.org
Cc: bruce.ashfield@gmail.com
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798068877; l=6597;
 i=thomas@roosesweb.de; s=20261222; h=from:subject:message-id;
 bh=hrAlgeG0uKm4F4xj7aJgrhcehjtLm7JqbMssHujmz34=;
 b=o2QkM7bbi7P4tHmkpLDNc9MCD1cVDbIbaBDMVQy04pr2soqgVWosLH/N053tmDr/fxUihDxEg
 grvGlqFhc7yD79OR+Xr4G0v25W4q0evAj7z9yhueuLWn/wn0pwcNprl
X-Developer-Key: i=thomas@roosesweb.de; a=ed25519;
 pk=GZwKL/Qvq2KBmk/P/CZ47Z5bSM9Exb7p633PoRhVb8E=
X-Endpoint-Received: by B4 Relay for thomas@roosesweb.de/20261222 with auth_id=1967
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add libkrunfw 5.6.5, a Linux kernel as a shared library. libkrun loads it
and starts it in the virtual machine.

Use version 5.x, as libkrun 1.x loads libkrunfw.so.5. The kernel source is
the one that upstream uses. Its patches are needed for the default network of
crun, which forwards the sockets of the guest to the host.

Upstream has no tests. The ptest loads the library like libkrun does and
checks the ABI version and the kernel in it.

Co-Authored-By: Claude Opus 5.6 <noreply@anthropic.com>
Signed-off-by: Thomas Roos <thomas@roosesweb.de>
---
 recipes-containers/libkrunfw/files/run-ptest       |  3 +
 .../libkrunfw/files/test-libkrunfw.c               | 45 +++++++++++
 recipes-containers/libkrunfw/libkrunfw_5.6.5.bb    | 86 ++++++++++++++++++++++
 3 files changed, 134 insertions(+)

diff --git a/recipes-containers/libkrunfw/files/run-ptest b/recipes-containers/libkrunfw/files/run-ptest
new file mode 100755
index 00000000..cb01ff63
--- /dev/null
+++ b/recipes-containers/libkrunfw/files/run-ptest
@@ -0,0 +1,3 @@
+#!/bin/sh
+# Upstream has no tests
+exec ./test-libkrunfw
diff --git a/recipes-containers/libkrunfw/files/test-libkrunfw.c b/recipes-containers/libkrunfw/files/test-libkrunfw.c
new file mode 100644
index 00000000..6b720acb
--- /dev/null
+++ b/recipes-containers/libkrunfw/files/test-libkrunfw.c
@@ -0,0 +1,45 @@
+/* SPDX-License-Identifier: LGPL-2.1-only */
+/* Load the library like libkrun does and look at the kernel in it. */
+#define _GNU_SOURCE
+#include <dlfcn.h>
+#include <stdint.h>
+#include <stdio.h>
+#include <string.h>
+#include <unistd.h>
+
+static int failed;
+
+static void result(int ok, const char *name)
+{
+	printf("%s: %s\n", ok ? "PASS" : "FAIL", name);
+	failed |= !ok;
+}
+
+int main(void)
+{
+	static const char version[] = "Linux version " KERNEL_VERSION;
+	size_t load = 0, entry = 0, size = 0;
+	size_t page = sysconf(_SC_PAGESIZE);
+	char *(*get_kernel)(size_t *, size_t *, size_t *);
+	int (*get_version)(void);
+	char *kernel;
+	void *lib = dlopen("libkrunfw.so.5", RTLD_NOW);
+
+	result(lib != NULL, "load");
+	if (!lib) {
+		puts(dlerror());
+		return 1;
+	}
+	get_version = (int (*)(void))dlsym(lib, "krunfw_get_version");
+	get_kernel = (char *(*)(size_t *, size_t *, size_t *))dlsym(lib, "krunfw_get_kernel");
+	result(get_version && get_kernel, "symbols");
+	if (!get_version || !get_kernel)
+		return 1;
+
+	result(get_version() == 5, "abi-version");
+	kernel = get_kernel(&load, &entry, &size);
+	result(kernel && size > 1024 * 1024, "kernel-size");
+	result((uintptr_t)kernel % page == 0 && size % page == 0, "kernel-page-aligned");
+	result(kernel && memmem(kernel, size, version, strlen(version)), "kernel-version");
+	return failed;
+}
diff --git a/recipes-containers/libkrunfw/libkrunfw_5.6.5.bb b/recipes-containers/libkrunfw/libkrunfw_5.6.5.bb
new file mode 100644
index 00000000..bd442597
--- /dev/null
+++ b/recipes-containers/libkrunfw/libkrunfw_5.6.5.bb
@@ -0,0 +1,86 @@
+SUMMARY = "Linux kernel for the virtual machines of libkrun"
+DESCRIPTION = "A Linux kernel as a shared library. libkrun loads it and starts it in the virtual machine."
+HOMEPAGE = "https://github.com/libkrun/libkrunfw"
+BUGTRACKER = "https://github.com/libkrun/libkrunfw/issues"
+SECTION = "libs"
+# The kernel, and the code that puts it into the library
+LICENSE = "GPL-2.0-only AND LGPL-2.1-only"
+LIC_FILES_CHKSUM = "\
+    file://LICENSE-GPL-2.0-only;md5=e6a75371ba4d16749254a51215d13f97 \
+    file://LICENSE-LGPL-2.1-only;md5=4fbd65380cdd255951079008b364516c \
+"
+
+DEPENDS = "bc-native bison-native elfutils-native flex-native openssl-native python3-pyelftools-native"
+
+# libkrun 1.19 loads libkrunfw.so.5, so stay with version 5.x.
+# The kernel has patches of libkrun, for example to forward the sockets of the guest
+# to the host (TSI), which is the default network of crun.
+KERNEL_PV = "6.12.115"
+SRC_URI = "\
+    git://github.com/libkrun/libkrunfw.git;protocol=https;branch=stable-5.6.x;name=libkrunfw;tag=v${PV} \
+    file://run-ptest \
+    file://test-libkrunfw.c \
+    git://github.com/libkrun/linux.git;protocol=https;branch=libkrunfw-linux-6.12.x;name=kernel;tag=v${PV}-${KERNEL_PV};destsuffix=linux \
+"
+SRCREV_libkrunfw = "b244d6177037fabd75518f1a95cc2d7fcedd258a"
+SRCREV_kernel = "6db8539e5cd9a40f54408de7991e2a115fa43fd9"
+SRCREV_FORMAT = "libkrunfw_kernel"
+UPSTREAM_CHECK_GITTAGREGEX = "v(?P<pver>5(\.\d+)+)"
+
+inherit kernel-arch ptest python3native
+
+KERNEL_S = "${UNPACKDIR}/linux"
+KERNEL_BUNDLE:x86-64 = "vmlinux"
+KERNEL_BUNDLE:aarch64 = "Image"
+KERNEL_BUNDLE:riscv64 = "Image"
+KERNEL_BINARY:x86-64 = "vmlinux"
+KERNEL_BINARY:aarch64 = "arch/arm64/boot/Image"
+KERNEL_BINARY:riscv64 = "arch/riscv/boot/Image"
+KERNEL_CONFIG_ARCH = "${HOST_ARCH}"
+
+# The kernel sets its own flags
+KERNEL_MAKE_ARGS = "\
+    -C ${KERNEL_S} O=${B}/linux \
+    CC='${KERNEL_CC}' LD='${KERNEL_LD}' AR='${KERNEL_AR}' OBJCOPY='${KERNEL_OBJCOPY}' STRIP='${KERNEL_STRIP}' \
+    HOSTCC='${BUILD_CC} ${BUILD_CFLAGS} ${BUILD_LDFLAGS}' \
+    KBUILD_BUILD_USER=oe-user KBUILD_BUILD_HOST=oe-host \
+"
+
+B = "${WORKDIR}/build"
+do_configure[cleandirs] = "${B}"
+do_configure() {
+    unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
+    install -d ${B}/linux
+    install -m 0644 ${S}/config-libkrunfw_${KERNEL_CONFIG_ARCH} ${B}/linux/.config
+    oe_runmake ${KERNEL_MAKE_ARGS} olddefconfig
+}
+
+do_compile() {
+    KBUILD_BUILD_TIMESTAMP="$(date -u -d @${SOURCE_DATE_EPOCH})"
+    export KBUILD_BUILD_TIMESTAMP
+    (
+        unset CFLAGS CPPFLAGS CXXFLAGS LDFLAGS
+        oe_runmake ${KERNEL_MAKE_ARGS} "$(basename ${KERNEL_BINARY})"
+    )
+    ${PYTHON} ${S}/bin2cbundle.py --os Linux -t ${KERNEL_BUNDLE} ${B}/linux/${KERNEL_BINARY} kernel.c
+    ${CC} ${LDFLAGS} -fPIC -DABI_VERSION=5 -shared -Wl,-soname,libkrunfw.so.5 -o libkrunfw.so.${PV} kernel.c
+}
+
+do_compile_ptest() {
+    ${CC} ${CFLAGS} ${LDFLAGS} -DKERNEL_VERSION='"${KERNEL_PV}"' -o test-libkrunfw ${UNPACKDIR}/test-libkrunfw.c
+}
+
+do_install() {
+    install -D -m 0755 ${B}/libkrunfw.so.${PV} ${D}${libdir}/libkrunfw.so.${PV}
+    ln -s libkrunfw.so.${PV} ${D}${libdir}/libkrunfw.so.5
+    ln -s libkrunfw.so.5 ${D}${libdir}/libkrunfw.so
+}
+
+do_install_ptest() {
+    install -m 0755 ${B}/test-libkrunfw ${D}${PTEST_PATH}/
+}
+
+# The library contains a whole kernel as data
+INHIBIT_PACKAGE_DEBUG_SPLIT = True
+
+COMPATIBLE_HOST = "(x86_64|aarch64|riscv64).*-linux"

-- 
2.56.1

