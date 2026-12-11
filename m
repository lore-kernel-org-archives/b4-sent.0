From: Igor Velkov <iav@iav.lv>
Date: Fri, 11 Dec 2026 02:14:18 +0000
Subject: [PATCH 5/6] cmd: lwip: wget: decompress while downloading
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-wget-unpack-v1-5-f1224fdfb171@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=11435; i=iav@iav.lv;
 h=from:subject:message-id; bh=TZXErd/D0CsD0X9z/m2mL9C9fOiRePO3zAoHQDduJxw=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSMZXbGr8c3jmp2+ib6n4Zt75bjXEWRx1Z7klJ6Vrfc
 v29mKepo5SFQYyLQVZMkWXCIY1bGUuu/vX3MH8AM4eVCWQIAxenAExk31NGhhltgm+EKhcySTYE
 qbtvuf38U/M+1S/iFzylf/1fyL2MK4Xhf9nWhAwRzgN/Nm73WPu4cJHcr/+pvuc+ueYunRUXWBp
 1lhkA
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add -d none|gz|zstd, which decompresses the download as it arrives and
writes out only the result: to the block device that -o names, or else
into memory at the load address. The compressed file is never kept, so
a compressed disk image can go straight from the server to the disk.

In memory the output goes as far as LMB lets a download go, and
fileaddr and filesize describe the output. Such a download does not set
the EFI boot device, so its stale value is cleared: bootefi needs the
address and size. As with a plain download, an empty result does not
start autostart. With -o, the length of compressed data does not bound
the output, so the early check against the target area applies only to
-d none and to no -d at all.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 cmd/Kconfig            |  6 ++--
 cmd/lwip/wget.c        | 89 +++++++++++++++++++++++++++++++++++++++++---------
 doc/usage/cmd/wget.rst | 44 +++++++++++++++++++++++--
 3 files changed, 120 insertions(+), 19 deletions(-)

diff --git a/cmd/Kconfig b/cmd/Kconfig
index 894fb776eeb..492b50bb45a 100644
--- a/cmd/Kconfig
+++ b/cmd/Kconfig
@@ -2359,14 +2359,16 @@ config WGET_HTTPS
 	  Enable TLS over http for wget.
 
 config WGET_STREAM
-	bool "wget -o: write the download to a block device"
+	bool "wget -o and -d: write or decompress the download as it arrives"
 	depends on CMD_WGET && NET_LWIP && BLK && PARTITIONS
 	default y
 	select STREAM_SINK
 	help
 	  Add wget options that write the download to a block device, or
 	  a partition of it, while it arrives, so a disk image never has
-	  to fit in RAM.
+	  to fit in RAM, and that decompress it on the way, to a block
+	  device or into memory. STREAM_SINK_GZIP and STREAM_SINK_ZSTD
+	  choose the formats.
 
 config WGET_CACERT
 	bool "wget cacert"
diff --git a/cmd/lwip/wget.c b/cmd/lwip/wget.c
index 63f6cf4bd8f..6c185cb99ac 100644
--- a/cmd/lwip/wget.c
+++ b/cmd/lwip/wget.c
@@ -2,6 +2,7 @@
 /* Copyright (C) 2024-2025 Linaro Ltd. */
 
 #include <command.h>
+#include <efi_loader.h>
 #include <env.h>
 #include <image.h>
 #include <mapmem.h>
@@ -18,7 +19,7 @@
 #include <linux/sizes.h>
 #endif
 
-U_BOOT_CMD(wget, 9, 1, do_wget,
+U_BOOT_CMD(wget, 11, 1, do_wget,
 	   "boot image via network using HTTP/HTTPS protocol"
 #if defined(CONFIG_WGET_CACERT)
 	   "\nwget cacert - configure wget root certificates"
@@ -29,11 +30,14 @@ U_BOOT_CMD(wget, 9, 1, do_wget,
 	   "    - load file"
 #if defined(CONFIG_WGET_STREAM)
 	   "\nwget -o <interface> <dev>[.<hwpart>][:<part>|#<name>]\n"
-	   "     [-s offs] [-b wbuf] url\n"
+	   "     [-s offs] [-b wbuf] [-d format] url\n"
 	   "    - write the file to a block device while it arrives;\n"
 	   "      without a partition to the whole device; offs is a byte\n"
 	   "      offset (hex) into the device or partition; wbuf is the\n"
 	   "      write buffer size (hex, default 100000)"
+	   "\nwget -d format [loadAddress] url\n"
+	   "    - decompress the file into memory while it arrives;\n"
+	   "      format is none, gz or zstd, as the build supports"
 #endif
 #if defined(CONFIG_WGET_CACERT)
 	   "\nwget cacert <address> <length>\n"
@@ -225,9 +229,13 @@ static int parse_hex_u64(const char *str, u64 *val)
 	return 0;
 }
 
-/* Download @url and write it to a block device while it arrives. */
+/*
+ * Download @url and write it, decoded from @format, while it arrives: to a
+ * block device when @ifname is set, else into memory at @dst_addr.
+ */
 static int wget_stream(const char *ifname, const char *dev_part, u64 offs,
-		       ulong wbuf, char *url)
+		       ulong wbuf, enum sink_format format, ulong dst_addr,
+		       char *url, u64 *written)
 {
 	struct wget_http_info info = {
 		.method = WGET_HTTP_METHOD_GET,
@@ -240,15 +248,29 @@ static int wget_stream(const char *ifname, const char *dev_part, u64 offs,
 	u64 outlen;
 	int ret;
 
-	if (sink_blk_area(ifname, dev_part, offs, &dev, &start, &count))
-		return CMD_RET_FAILURE;
-	s = sink_to_blk(dev, start, count, wbuf);
+	if (ifname) {
+		if (sink_blk_area(ifname, dev_part, offs, &dev, &start, &count))
+			return CMD_RET_FAILURE;
+		s = sink_to_blk(dev, start, count, wbuf);
+	} else {
+		/* as far as LMB lets the output go, as for any download */
+		s = sink_to_mem(dst_addr, ULONG_MAX - dst_addr);
+	}
 	if (!s)
 		return CMD_RET_FAILURE;
+	if (sink_set_format(s, format)) {
+		sink_abort(s);
+		return CMD_RET_FAILURE;
+	}
 
-	/* refuse a file that cannot fit before any of it is written */
-	info.buffer_size = (u64)count * dev->blksz;
-	info.check_buffer_size = true;
+	/*
+	 * Refuse a file that cannot fit before any of it is written. The
+	 * length of compressed data does not tell the length of the output.
+	 */
+	if (ifname && format == SINK_RAW) {
+		info.buffer_size = (u64)count * dev->blksz;
+		info.check_buffer_size = true;
+	}
 	info.sink_priv = s;
 	ret = wget_request(0, url, &info);
 	wget_info = &default_wget_info;
@@ -261,13 +283,21 @@ static int wget_stream(const char *ifname, const char *dev_part, u64 offs,
 	if (sink_finish(s, &outlen))
 		return CMD_RET_FAILURE;
 
-	/* the file is not in memory: no fileaddr goes with this filesize */
 	snprintf(size, sizeof(size), "%llx", outlen);
-	if (env_set("filesize", size) || env_set("fileaddr", NULL)) {
-		log_err("Could not set filesize or delete fileaddr\n");
+	if (ifname) {
+		/* the file is not in memory: no fileaddr goes with this filesize */
+		ret = env_set("filesize", size) || env_set("fileaddr", NULL);
+	} else {
+		ret = env_set("filesize", size) ||
+		      env_set_hex("fileaddr", dst_addr);
+	}
+	if (ret) {
+		log_err("Could not set filesize or fileaddr\n");
 		return CMD_RET_FAILURE;
 	}
 	printf("%llu bytes written\n", outlen);
+	if (written)
+		*written = outlen;
 
 	return CMD_RET_SUCCESS;
 }
@@ -284,6 +314,8 @@ int do_wget(struct cmd_tbl *cmdtp, int flag, int argc, char * const argv[])
 	u64 offs = 0, val;
 	ulong wbuf = SZ_1M;
 	bool has_offs = false, has_wbuf = false;
+	int format = -1;
+	u64 written;
 #endif
 
 	wget_info = &default_wget_info;
@@ -308,8 +340,14 @@ int do_wget(struct cmd_tbl *cmdtp, int flag, int argc, char * const argv[])
 			has_wbuf = true;
 			argc -= 2;
 			argv += 2;
+		} else if (!strcmp(argv[1], "-d") && argc > 2 && format < 0) {
+			format = sink_format_parse(argv[2]);
+			if (format < 0)
+				return CMD_RET_USAGE;
+			argc -= 2;
+			argv += 2;
 		} else if (!strcmp(argv[1], "-o") || !strcmp(argv[1], "-s") ||
-			   !strcmp(argv[1], "-b")) {
+			   !strcmp(argv[1], "-b") || !strcmp(argv[1], "-d")) {
 			return CMD_RET_USAGE;
 		} else {
 			/* a path that starts with '-' */
@@ -321,6 +359,13 @@ int do_wget(struct cmd_tbl *cmdtp, int flag, int argc, char * const argv[])
 		return CMD_RET_USAGE;
 	if (ifname && argc != 2)
 		return CMD_RET_USAGE;
+	/*
+	 * -d downloads a file: it does not go with the cacert subcommand,
+	 * which takes the forms that the checks below take
+	 */
+	if (format >= 0 && (argc == 3 || argc == 4) &&
+	    !strncmp(argv[1], "cacert", strlen("cacert")))
+		return CMD_RET_USAGE;
 	/* an empty line must not write the device again */
 	if (ifname && (flag & CMD_FLAG_REPEAT))
 		return CMD_RET_SUCCESS;
@@ -362,7 +407,21 @@ int do_wget(struct cmd_tbl *cmdtp, int flag, int argc, char * const argv[])
 
 #if CONFIG_IS_ENABLED(WGET_STREAM)
 	if (ifname)
-		return wget_stream(ifname, dev_part, offs, wbuf, nurl);
+		return wget_stream(ifname, dev_part, offs, wbuf,
+				   format < 0 ? SINK_RAW : format, 0, nurl, NULL);
+	if (format >= 0) {
+		if (wget_stream(NULL, NULL, 0, 0, format, dst_addr, nurl,
+				&written))
+			return CMD_RET_FAILURE;
+		/* the EFI boot device must not describe an earlier download */
+		efi_clear_bootdev();
+		/* nothing to boot, as for an empty plain download */
+		if (!written)
+			return CMD_RET_SUCCESS;
+		image_load_addr = dst_addr;
+		/* argv[0] is past the options here */
+		return bootm_maybe_autostart(cmdtp, cmdtp->name);
+	}
 #endif
 
 	if (wget_do_request(dst_addr, nurl))
diff --git a/doc/usage/cmd/wget.rst b/doc/usage/cmd/wget.rst
index d14b70844c7..c12c6a39e85 100644
--- a/doc/usage/cmd/wget.rst
+++ b/doc/usage/cmd/wget.rst
@@ -16,7 +16,8 @@ Synopsis
     wget cacert none|optional|required  # lwIP only
     wget cacert <address> <size>        # lwIP only
     wget -o <interface> <dev>[.<hwpart>][:<part>|#<name>]
-         [-s offs] [-b wbuf] url        # lwIP only
+         [-s offs] [-b wbuf] [-d format] url  # lwIP only
+    wget -d format [address] url        # lwIP only
 
 
 Description
@@ -121,6 +122,43 @@ bytes written and deletes fileaddr. Each option may be given once.
 
 -s and -b need -o; a download into memory goes to the address given.
 
+Decompressing while downloading (lwIP only)
+~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~~
+
+With -d, wget decompresses the file as it arrives and writes out only the
+result, to the block device that -o names or else into memory. The
+compressed file is never kept: with -o neither it nor the output has to fit
+in RAM, and in memory only the output has to.
+
+\-d format
+    format of the file: none, gz or zstd. gz takes one or more gzip members
+    and zstd one or more zstd frames, one after the other. none writes the
+    file as it is. A format that the build cannot decode is refused.
+
+Output stops with an error where it would not fit: at the end of the target
+area of -o, or in memory where it reaches memory that LMB does not let a
+download take, such as U-Boot itself, or the end of RAM. It may take memory
+that a previous download used. A file that stops before the end of its last
+member or frame
+fails, and so does one whose checksum does not match, where the file carries
+one; what was written before the error stays.
+With -o, the length of a compressed file does not bound its output, so such
+a file is not refused before the download begins.
+
+On success wget sets filesize to the number of bytes written; in memory it
+sets fileaddr to the address, and with -o it deletes fileaddr. A file
+decompressed into memory is not an EFI boot source: boot it with
+"bootefi <address>:<size>". zstd needs a window as large as the first frame
+asks for, up to 1 GiB; one that malloc() cannot hold comes from memory that
+is free in LMB. A later frame that needs a larger window may fail.
+
+Writing a compressed disk image to an eMMC, and a gzip file into memory:
+
+::
+
+   => wget -d zstd -o mmc 0 http://192.168.1.65/disk.img.zst
+   => wget -d gz ${loadaddr} http://192.168.1.65/Image.gz
+
 
 Examples
 --------
@@ -272,7 +310,9 @@ To enable lwIP support set CONFIG_NET_LWIP=y. In this case, root certificates
 support can be enabled via CONFIG_WGET_BUILTIN_CACERT=y
 CONFIG_WGET_BUILTIN_CACERT_PATH=<some path> (for built-in certificates) and/or
 CONFIG_WGET_CACERT=y (for the wget cacert command). CONFIG_WGET_STREAM=y adds
-the -o, -s and -b options.
+the -o, -s, -b and -d options; CONFIG_STREAM_SINK_GZIP=y and
+CONFIG_STREAM_SINK_ZSTD=y let -d decode gz and zstd, and -d into memory needs
+CONFIG_LMB=y.
 
 TCP Selective Acknowledgments in the legacy network stack can be enabled via
 CONFIG_PROT_TCP_SACK=y. This will improve the download speed. Selective

-- 
2.43.0

