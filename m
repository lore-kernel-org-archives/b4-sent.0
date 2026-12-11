From: Igor Velkov <iav@iav.lv>
Date: Fri, 11 Dec 2026 02:14:19 +0000
Subject: [PATCH 6/6] cmd: add zstdwrite
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-wget-unpack-v1-6-f1224fdfb171@iav.lv>
References: <20261211-b4-wget-unpack-v1-0-f1224fdfb171@iav.lv>
In-Reply-To: <20261211-b4-wget-unpack-v1-0-f1224fdfb171@iav.lv>
To: Jerome Forissier <jerome.forissier@arm.com>, 
 Tom Rini <trini@konsulko.com>
Cc: Simon Glass <sjg@chromium.org>, 
 Heinrich Schuchardt <xypron.glpk@gmx.de>, 
 Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Adriano Cordova <adrianox@gmail.com>, 
 James Hilliard <james.hilliard1@gmail.com>, u-boot@lists.u-boot-project.org, 
 Igor Velkov <iav@iav.lv>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=14211; i=iav@iav.lv;
 h=from:subject:message-id; bh=PSxRQltwssvXdt1MUfmMreSn7R87QR5pjmSc/qGnJrY=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSMZXCeZGStnLLkrg+vojg7/xg/Xxe41vO//s8TE3nL
 D0RoOvTUcrCIMbFICumyDLhkMatjCVX//p7mD+AmcPKBDKEgYtTACYy35jhf3TL1Ty+7rbUVe9d
 Z0lftVoQIXJn1eHwP59DvXS32zYWeTL8T/fy/7zQaHpcd8iWKLEc+9SMBxkLtmY5ScTNeWVxRCm
 RCwA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add zstdwrite, which decompresses a zstd image in memory and writes it
to a block device or a partition of it, as gzwrite does for gzip. Only
the compressed image has to be in memory, and the target is named as for
wget -o, so that a partition can be given by number or by name.

The image is reserved in LMB first, so that a zstd window which has to
come from LMB does not land on it. LMB reserves all of it or nothing: an
image in RAM that it refuses is refused too, and one outside RAM, such
as in flash, is decoded as it is. Ctrl-C stops the command between two
pieces of 64 KiB of input. The test writes an image
1 KiB into mmc2 and checks the data, the block before it and the padding
after it, and refuses numbers that are not hex or do not fit 64 bits.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 cmd/Kconfig                 |  10 ++++
 cmd/Makefile                |   1 +
 cmd/zstdwrite.c             | 115 ++++++++++++++++++++++++++++++++++++++++++++
 configs/sandbox_defconfig   |   3 +-
 doc/usage/cmd/zstdwrite.rst |  77 +++++++++++++++++++++++++++++
 test/cmd/Makefile           |   1 +
 test/cmd/zstdwrite.c        | 104 +++++++++++++++++++++++++++++++++++++++
 7 files changed, 309 insertions(+), 2 deletions(-)

diff --git a/cmd/Kconfig b/cmd/Kconfig
index 492b50bb45a..209dcc12acd 100644
--- a/cmd/Kconfig
+++ b/cmd/Kconfig
@@ -1118,6 +1118,16 @@ config CMD_UNZIP
 	help
 	  Uncompress a zip-compressed memory region.
 
+config CMD_ZSTDWRITE
+	bool "zstdwrite"
+	depends on BLK && PARTITIONS && LMB
+	select STREAM_SINK
+	select STREAM_SINK_ZSTD
+	help
+	  Decompress a zstd image from memory and write it to a block
+	  device or a partition of it, as gzwrite does for gzip. The image
+	  may be larger than RAM once decompressed.
+
 config CMD_ZIP
 	bool "zip"
 	select GZIP_COMPRESSED
diff --git a/cmd/Makefile b/cmd/Makefile
index 7c3db81e524..24e25f2db78 100644
--- a/cmd/Makefile
+++ b/cmd/Makefile
@@ -203,6 +203,7 @@ obj-$(CONFIG_CMD_UPL) += upl.o
 obj-$(CONFIG_CMD_VIRTIO) += virtio.o
 obj-$(CONFIG_CMD_WDT) += wdt.o
 obj-$(CONFIG_CMD_LZMADEC) += lzmadec.o
+obj-$(CONFIG_CMD_ZSTDWRITE) += zstdwrite.o
 obj-$(CONFIG_CMD_UFS) += ufs.o
 obj-$(CONFIG_CMD_USB) += usb.o disk.o
 obj-$(CONFIG_CMD_VIDCONSOLE) += video.o
diff --git a/cmd/zstdwrite.c b/cmd/zstdwrite.c
new file mode 100644
index 00000000000..085a1849f05
--- /dev/null
+++ b/cmd/zstdwrite.c
@@ -0,0 +1,115 @@
+// SPDX-License-Identifier: GPL-2.0+
+/*
+ * Decompress a zstd image from memory onto a block device
+ */
+
+#include <command.h>
+#include <console.h>
+#include <limits.h>
+#include <lmb.h>
+#include <mapmem.h>
+#include <stream_sink.h>
+#include <vsprintf.h>
+#include <asm/global_data.h>
+#include <linux/ctype.h>
+#include <linux/errno.h>
+#include <linux/kernel.h>
+#include <linux/sizes.h>
+
+/* input fed to the decoder between two checks for Ctrl-C */
+#define PIECE	SZ_64K
+
+DECLARE_GLOBAL_DATA_PTR;
+
+/*
+ * Parse a hex number of 1 to 16 digits, with or without 0x; 0 on success.
+ * simple_strtoull() alone takes "0x" for 0 and wraps a longer number.
+ */
+static int zstdwrite_hex(const char *str, u64 *val)
+{
+	const char *digits = str;
+	char *end;
+
+	if (digits[0] == '0' && tolower(digits[1]) == 'x')
+		digits += 2;
+	*val = simple_strtoull(str, &end, 16);
+	if (end == digits || end - digits > 16 || *end)
+		return -EINVAL;
+
+	return 0;
+}
+
+static int do_zstdwrite(struct cmd_tbl *cmdtp, int flag, int argc,
+			char *const argv[])
+{
+	u64 addr, len, wbuf = SZ_1M, offs = 0, done, n, outlen;
+	struct stream_sink *s;
+	lbaint_t start, count;
+	struct blk_desc *dev;
+	const u8 *src;
+	int ret = 0;
+
+	if (argc < 5 || zstdwrite_hex(argv[3], &addr) ||
+	    zstdwrite_hex(argv[4], &len) ||
+	    (argc > 5 && zstdwrite_hex(argv[5], &wbuf)) ||
+	    (argc > 6 && zstdwrite_hex(argv[6], &offs)) ||
+	    addr > ULONG_MAX || len > ULONG_MAX - addr || wbuf > ULONG_MAX)
+		return CMD_RET_USAGE;
+	if (sink_blk_area(argv[1], argv[2], offs, &dev, &start, &count))
+		return CMD_RET_FAILURE;
+
+	/*
+	 * Keep the zstd window, which may come from LMB, off the input. LMB
+	 * reserves all of it or nothing, and gives out no memory outside
+	 * ram_base..ram_top: an input it refuses is used only if none of it
+	 * lies there, such as one in flash.
+	 */
+	if (lmb_read_check(addr, len) && addr < gd->ram_top &&
+	    addr + len > gd->ram_base) {
+		printf("zstdwrite: cannot reserve the input at %#llx in LMB\n",
+		       addr);
+		return CMD_RET_FAILURE;
+	}
+
+	s = sink_to_blk(dev, start, count, wbuf);
+	if (!s)
+		return CMD_RET_FAILURE;
+	if (sink_set_format(s, SINK_ZSTD)) {
+		sink_abort(s);
+		return CMD_RET_FAILURE;
+	}
+
+	src = map_sysmem(addr, len);
+	for (done = 0; done < len && !ret; done += n) {
+		n = min(len - done, (u64)PIECE);
+		ret = sink_write(s, src + done, n);
+		/* after the last piece only the finish is left: no stop there */
+		if (!ret && done + n < len && ctrlc()) {
+			puts("abort\n");
+			ret = -EINTR;
+		}
+	}
+	unmap_sysmem(src);
+
+	if (ret) {
+		sink_abort(s);
+		return CMD_RET_FAILURE;
+	}
+	if (sink_finish(s, &outlen))
+		return CMD_RET_FAILURE;
+	printf("%llu bytes written\n", outlen);
+
+	return CMD_RET_SUCCESS;
+}
+
+U_BOOT_CMD(
+	zstdwrite, 7, 0, do_zstdwrite,
+	"decompress zstd from memory and write it to a block device",
+	"<interface> <dev>[.<hwpart>][:<part>|#<name>] <addr> <length>\n"
+	"    [wbuf=100000 [offs=0]]\n"
+	"\twithout a partition, zstdwrite writes to the whole device\n"
+	"\twbuf is the size in bytes (hex) of the write buffer,\n"
+	"\t\ta multiple of the block size\n"
+	"\toffs is the output start offset in bytes (hex) into the\n"
+	"\t\tdevice or partition, a multiple of the block size"
+);
diff --git a/configs/sandbox_defconfig b/configs/sandbox_defconfig
index 6e92e22c96f..5330de09733 100644
--- a/configs/sandbox_defconfig
+++ b/configs/sandbox_defconfig
@@ -81,6 +81,7 @@ CONFIG_CMD_MD5SUM=y
 CONFIG_CMD_MEM_SEARCH=y
 CONFIG_CMD_MX_CYCLIC=y
 CONFIG_CMD_MEMTEST=y
+CONFIG_CMD_ZSTDWRITE=y
 CONFIG_CMD_ZIP=y
 CONFIG_CMD_CLK=y
 CONFIG_CMD_DEMO=y
@@ -411,9 +412,7 @@ CONFIG_ECDSA_VERIFY=y
 CONFIG_RSASSA_PSS=y
 CONFIG_TPM=y
 CONFIG_TPM_AUTOSTART=y
-CONFIG_STREAM_SINK=y
 CONFIG_STREAM_SINK_GZIP=y
-CONFIG_STREAM_SINK_ZSTD=y
 CONFIG_ERRNO_STR=y
 CONFIG_GETOPT=y
 CONFIG_TEST_FDTDEC=y
diff --git a/doc/usage/cmd/zstdwrite.rst b/doc/usage/cmd/zstdwrite.rst
new file mode 100644
index 00000000000..7728447eb8b
--- /dev/null
+++ b/doc/usage/cmd/zstdwrite.rst
@@ -0,0 +1,77 @@
+.. SPDX-License-Identifier: GPL-2.0+:
+
+.. index::
+   single: zstdwrite (command)
+
+zstdwrite command
+=================
+
+Synopsis
+--------
+
+::
+
+    zstdwrite <interface> <dev>[.<hwpart>][:<part>|#<name>] <addr> <length>
+              [wbuf [offs]]
+
+Description
+-----------
+
+The zstdwrite command decompresses a zstd image in memory and writes it to a
+block device, or a partition of it, as gzwrite does for gzip. Only the
+compressed image has to be in memory: the output goes to the device through
+the write buffer, so it may be larger than RAM.
+
+The image may hold more than one zstd frame; they are decoded one after the
+other. The decoder window is sized for the first frame, up to 1 GiB, so a
+later frame that needs a larger one may fail; a window that malloc() cannot
+hold comes from memory that is free in LMB. zstdwrite reserves the image in
+LMB first, so that the window does not land on it, and refuses an image in
+RAM that it cannot reserve; one outside RAM, such as in flash, is used as it
+is. zstdwrite pads the last partial block with zeroes. It fails when the
+image stops before the end of its last frame, when a checksum that the image
+carries does not match, and when the output does not fit in the target; what
+was written before the error stays. Ctrl-C stops it between two pieces of
+64 KiB of input, which may decompress to much more.
+
+interface, dev, hwpart, part, name
+    the target, given as for wget -o (see :doc:`wget`): without a partition
+    the whole device (or hardware partition), also when the device has a
+    partition table; with a partition number (hex) or name, that partition.
+
+addr
+    address (hex) of the image in memory
+
+length
+    size (hex) of the image in bytes
+
+wbuf
+    size (hex) of the write buffer, a multiple of the block size; 100000
+    (1 MiB) by default
+
+offs
+    byte offset (hex) into the target where the output starts, a multiple
+    of the block size; 0 by default
+
+Example
+-------
+
+::
+
+    => wget ${loadaddr} http://192.168.1.65/disk.img.zst
+    => zstdwrite mmc 0 ${loadaddr} ${filesize}
+    => zstdwrite mmc 0#rootfs ${loadaddr} ${filesize} 400000
+    => zstdwrite mmc 0 ${loadaddr} ${filesize} 100000 8000
+
+The second form writes into the partition named "rootfs" with a 4 MiB write
+buffer; the third writes 32 KiB into the device.
+
+Configuration
+-------------
+
+The command is available if CONFIG_CMD_ZSTDWRITE=y.
+
+Return value
+------------
+
+The return value $? is 0 (true) on success and 1 (false) on failure.
diff --git a/test/cmd/Makefile b/test/cmd/Makefile
index 9ecc665262a..de50ceeff8f 100644
--- a/test/cmd/Makefile
+++ b/test/cmd/Makefile
@@ -43,6 +43,7 @@ obj-$(CONFIG_CMD_PWM) += pwm.o
 obj-$(CONFIG_CMD_READ) += rw.o
 obj-$(CONFIG_CMD_SETEXPR) += setexpr.o
 obj-$(CONFIG_CMD_TEMPERATURE) += temperature.o
+obj-$(CONFIG_CMD_ZSTDWRITE) += zstdwrite.o
 ifeq ($(CONFIG_CMD_WDT)$(CONFIG_WDT_GPIO)$(CONFIG_WDT_SANDBOX),yyy)
 obj-y += wdt.o
 endif
diff --git a/test/cmd/zstdwrite.c b/test/cmd/zstdwrite.c
new file mode 100644
index 00000000000..21f59eb20ac
--- /dev/null
+++ b/test/cmd/zstdwrite.c
@@ -0,0 +1,104 @@
+// SPDX-License-Identifier: GPL-2.0+
+/*
+ * Test for the zstdwrite command
+ */
+
+#include <blk.h>
+#include <command.h>
+#include <env.h>
+#include <mapmem.h>
+#include <part.h>
+#include <test/cmd.h>
+#include <test/test.h>
+#include <test/ut.h>
+#include <linux/string.h>
+
+/* 256 bytes from the generator below with seed 4, then zeroes, 4000 in all */
+#define VEC_LEN		4000
+#define VEC_FILLED	256
+
+/* zstd -19, with a checksum */
+static const u8 vec_zst[] = {
+	0x28, 0xb5, 0x2f, 0xfd, 0x64, 0xa0, 0x0e, 0x55, 0x08, 0x00, 0x14, 0x10,
+	0x00, 0x19, 0x66, 0xfb, 0x7f, 0x2f, 0x90, 0x82, 0x95, 0x42, 0x4b, 0x45,
+	0x79, 0x9d, 0x17, 0x67, 0xe5, 0xb5, 0x93, 0x80, 0x81, 0x29, 0xca, 0xf3,
+	0x10, 0x7a, 0x43, 0x0f, 0x5d, 0x8a, 0xc7, 0xe8, 0xe3, 0xd6, 0xf0, 0xf3,
+	0x3f, 0x73, 0x76, 0x64, 0x56, 0xca, 0x39, 0x48, 0x46, 0x13, 0x0e, 0x61,
+	0x0e, 0x92, 0x4a, 0xc5, 0xfc, 0x94, 0x0f, 0x35, 0xda, 0x28, 0x59, 0x3e,
+	0xd7, 0x9e, 0xc7, 0x12, 0x37, 0xc1, 0x2a, 0x24, 0xba, 0xd3, 0xcf, 0x85,
+	0xcd, 0x4d, 0x8c, 0x01, 0x73, 0x53, 0x8d, 0xf8, 0xf2, 0xf9, 0xdc, 0xfe,
+	0x3d, 0x38, 0xb1, 0x32, 0x25, 0xae, 0x7f, 0x5f, 0x3e, 0x19, 0xbb, 0xd4,
+	0x92, 0x92, 0x6a, 0x03, 0x08, 0x89, 0x71, 0xdc, 0x92, 0x84, 0x9c, 0xe7,
+	0x1a, 0x97, 0x6c, 0x24, 0x2a, 0xa2, 0xa1, 0xa3, 0x5d, 0x4d, 0x8a, 0xe2,
+	0x89, 0xc4, 0x0f, 0xe9, 0xaa, 0x33, 0x7b, 0x27, 0x8d, 0x00, 0x0a, 0x0b,
+	0x41, 0xcb, 0x36, 0x62, 0x3d, 0x27, 0xc2, 0x73, 0x51, 0x15, 0x83, 0xdc,
+	0x4e, 0x45, 0xf1, 0x2a, 0x74, 0x0b, 0x71, 0x3b, 0xa0, 0x22, 0x60, 0x54,
+	0x32, 0x24, 0xdf, 0x02, 0xbf, 0xc5, 0x61, 0xb1, 0x7c, 0xd3, 0xf5, 0x0e,
+	0x65, 0xee, 0x54, 0x1c, 0x30, 0x07, 0xaa, 0x18, 0xf5, 0x99, 0x25, 0x0e,
+	0x9a, 0xaa, 0x3e, 0x37, 0x00, 0x80, 0xca, 0x19, 0xef, 0x24, 0xbf, 0x5d,
+	0xc2, 0x98, 0xc7, 0x6f, 0xd2, 0xd7, 0x87, 0xd8, 0xa3, 0x91, 0xac, 0x5b,
+	0xd1, 0xa3, 0xba, 0xd1, 0xb8, 0x58, 0x93, 0xc4, 0xe6, 0x62, 0xca, 0xce,
+	0x42, 0x96, 0xa5, 0xb0, 0xf9, 0x6b, 0xf4, 0x31, 0x2c, 0x30, 0x94, 0xbd,
+	0x5a, 0x10, 0xc2, 0xb9, 0x8f, 0xc8, 0x21, 0xa7, 0x4a, 0x22, 0x89, 0xfe,
+	0x2f, 0x38, 0x95, 0xc7, 0x71, 0x6a, 0xeb, 0xf7, 0xfd, 0x1c, 0x4a, 0x8f,
+	0x67, 0x30, 0x55, 0x76, 0x00, 0x01, 0x00, 0x01, 0x9c, 0xf6, 0xc1, 0x14,
+	0x5c, 0x1b, 0x4e, 0x70,
+};
+
+static void fill(u8 *buf, size_t len, unsigned int seed)
+{
+	while (len--) {
+		*buf++ = seed >> 16;
+		seed = seed * 1103515245 + 12345;
+	}
+}
+
+static int cmd_test_zstdwrite(struct unit_test_state *uts)
+{
+	ulong addr = env_get_ulong("loadaddr", 16, 0);
+	u8 back[4608], head[VEC_FILLED];
+	struct blk_desc *desc;
+	u8 *in;
+
+	ut_asserteq(2, blk_get_device_by_str("mmc", "2", &desc));
+	in = map_sysmem(addr, sizeof(vec_zst));
+	memcpy(in, vec_zst, sizeof(vec_zst));
+
+	/* 1 KiB into the device, through a 1 KiB write buffer */
+	memset(back, 0xff, sizeof(back));
+	ut_asserteq(sizeof(back) / 512, blk_dwrite(desc, 1, 9, back));
+	ut_assertok(run_commandf("zstdwrite mmc 2 %lx %zx 400 400", addr,
+				 sizeof(vec_zst)));
+	ut_assert_nextline("%u bytes written", VEC_LEN);
+	ut_assert_console_end();
+	ut_asserteq(sizeof(back) / 512, blk_dread(desc, 1, 9, back));
+	fill(head, sizeof(head), 4);
+	/* block 1 lies before the offset and keeps what it held */
+	ut_assert(!memchr_inv(back, 0xff, 512));
+	ut_asserteq_mem(head, back + 512, VEC_FILLED);
+	/* the output, then the padding of its last block */
+	ut_assert(!memchr_inv(back + 512 + VEC_FILLED, 0, 4096 - VEC_FILLED));
+
+	/* arguments that are not hex numbers, or one too long to read */
+	ut_asserteq(1, run_commandf("zstdwrite mmc 2 %lx 12x", addr));
+	ut_assert_skip_to_line("Usage:");
+	console_record_reset();
+	ut_asserteq(1, run_commandf("zstdwrite mmc 2 %lx 0x", addr));
+	ut_assert_skip_to_line("Usage:");
+	console_record_reset();
+	ut_asserteq(1, run_commandf("zstdwrite mmc 2 %lx %zx 400 10000000000000000",
+				    addr, sizeof(vec_zst)));
+	ut_assert_skip_to_line("Usage:");
+	console_record_reset();
+
+	/* input that is not zstd */
+	in[0] ^= 1;
+	ut_asserteq(1, run_commandf("zstdwrite mmc 2 %lx %zx", addr,
+				    sizeof(vec_zst)));
+	console_record_reset();
+
+	unmap_sysmem(in);
+
+	return 0;
+}
+CMD_TEST(cmd_test_zstdwrite, UTF_CONSOLE | UTF_DM | UTF_SCAN_FDT);

-- 
2.43.0

