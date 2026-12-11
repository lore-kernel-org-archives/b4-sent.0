From: Igor Velkov <iav@iav.lv>
Date: Fri, 11 Dec 2026 02:14:16 +0000
Subject: [PATCH 3/6] lib: stream_sink: decompress gzip
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-b4-wget-unpack-v1-3-f1224fdfb171@iav.lv>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=16358; i=iav@iav.lv;
 h=from:subject:message-id; bh=cforRgawpyOBatGDx1jUAOann1GnhFwskuPB2Mb5ud8=;
 b=owGbwMvMwCVmNH1q96v4SmbG02pJDNnSMRX7uIranPZoXmlhkUhcWqjcYGd411PRV4uxX8irZ
 Yve5JUdpSwMYlwMsmKKLBMOadzKWHL1r7+H+QOYOaxMIEMYuDgFYCKHbRj+F1nvvLTt8VKeg1cs
 ZZgy3TdVSCxg/XltqXTpbD4H3+ZLNxj+O5spd05QaPY6FBPsMflZks7v2ecnnPt+0+az8S8fv6p
 oZgA=
X-Developer-Key: i=iav@iav.lv; a=openpgp;
 fpr=90C228DA68A4D5FD4F4837E03297958BEA5F7903
X-Endpoint-Received: by B4 Relay for iav@iav.lv/default with auth_id=1060
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add sink_set_format(), which makes a sink decode its input before it
writes it, and gzip as the first format: zlib reads the gzip header,
inflates into the write buffer or memory, and checks the trailer.
More members after the first one are decoded in turn, as gzip does.
sink_finish() fails when the input stops inside a member.

sink_format_parse() turns a name from the command line into a format,
"none" or "gz", and refuses a format that the build cannot decode.

The decoder comes with STREAM_SINK_GZIP, which selects GZIP and is off
by default, so that a board which does not decompress streams carries
neither the decoder nor zlib for it.

Signed-off-by: Igor Velkov <iav@iav.lv>
---
 configs/sandbox_defconfig |   1 +
 include/stream_sink.h     |  38 +++++++++-
 lib/Kconfig               |   8 ++
 lib/stream_sink.c         | 138 +++++++++++++++++++++++++++++++++-
 test/lib/stream_sink.c    | 188 +++++++++++++++++++++++++++++++++++++++++++++-
 5 files changed, 366 insertions(+), 7 deletions(-)

diff --git a/configs/sandbox_defconfig b/configs/sandbox_defconfig
index 4257e4f4478..0e7ac3a948e 100644
--- a/configs/sandbox_defconfig
+++ b/configs/sandbox_defconfig
@@ -412,6 +412,7 @@ CONFIG_RSASSA_PSS=y
 CONFIG_TPM=y
 CONFIG_TPM_AUTOSTART=y
 CONFIG_STREAM_SINK=y
+CONFIG_STREAM_SINK_GZIP=y
 CONFIG_ERRNO_STR=y
 CONFIG_GETOPT=y
 CONFIG_TEST_FDTDEC=y
diff --git a/include/stream_sink.h b/include/stream_sink.h
index 42372119e30..8a86bc0d6ec 100644
--- a/include/stream_sink.h
+++ b/include/stream_sink.h
@@ -11,6 +11,25 @@
 
 struct stream_sink;
 
+/**
+ * enum sink_format - format of the input of a sink
+ * @SINK_RAW:	the output is the input as is
+ * @SINK_GZIP:	gzip, one or more members
+ */
+enum sink_format {
+	SINK_RAW,
+	SINK_GZIP,
+};
+
+/**
+ * sink_format_parse() - get an input format from its name
+ *
+ * @name:	"none" or "gz"
+ * Return:	the format, or -EINVAL for an unknown name or one that this
+ *		build cannot decode
+ */
+int sink_format_parse(const char *name);
+
 /**
  * sink_to_blk() - start writing a stream to a block device
  *
@@ -37,6 +56,19 @@ struct stream_sink *sink_to_blk(struct blk_desc *dev, lbaint_t start,
  */
 struct stream_sink *sink_to_mem(ulong addr, ulong size);
 
+/**
+ * sink_set_format() - decode the input before writing it
+ *
+ * A new sink writes its input as is. Call this before the first
+ * sink_write() to decompress it instead; sink_finish() then also fails
+ * when the compressed stream stops short of its end.
+ *
+ * @s:		the sink
+ * @format:	format of the input
+ * Return:	0, or a negative error with the reason printed
+ */
+int sink_set_format(struct stream_sink *s, enum sink_format format);
+
 /**
  * sink_blk_area() - find the blocks that a command line names
  *
@@ -62,6 +94,8 @@ int sink_blk_area(const char *ifname, const char *dev_part, u64 offs,
 /**
  * sink_write() - feed the next piece of the stream
  *
+ * After an error every later call returns that error.
+ *
  * @s:		the sink
  * @buf:	input data
  * @len:	length of @buf
@@ -79,8 +113,8 @@ int sink_write(struct stream_sink *s, const void *buf, size_t len);
  * stream may have replaced it.
  *
  * @s:		the sink
- * @outlen:	if not NULL, receives the number of bytes that sink_write()
- *		took, also when the stream failed
+ * @outlen:	if not NULL, receives the number of output bytes, before any
+ *		padding, also when the stream failed
  * Return:	0, or a negative error with the reason printed
  */
 int sink_finish(struct stream_sink *s, u64 *outlen);
diff --git a/lib/Kconfig b/lib/Kconfig
index f5c8e82ee7d..b20d3b41531 100644
--- a/lib/Kconfig
+++ b/lib/Kconfig
@@ -1105,6 +1105,14 @@ config STREAM_SINK
 	  grow with the data: the sink needs its write buffer, and a
 	  decoder its own state and window.
 
+config STREAM_SINK_GZIP
+	bool "Decompress gzip in a stream sink"
+	depends on STREAM_SINK
+	select GZIP
+	help
+	  Let a stream sink take gzip input and write it out
+	  decompressed, as "wget -d gz" does.
+
 config ERRNO_STR
 	bool "Enable function for getting errno-related string message"
 	help
diff --git a/lib/stream_sink.c b/lib/stream_sink.c
index dbfadac63f6..1a48c59bdd5 100644
--- a/lib/stream_sink.c
+++ b/lib/stream_sink.c
@@ -17,6 +17,7 @@
 #include <part.h>
 #include <stream_sink.h>
 #include <u-boot/schedule.h>
+#include <u-boot/zlib.h>
 #include <vsprintf.h>
 #include <linux/ctype.h>
 #include <linux/errno.h>
@@ -51,6 +52,15 @@ struct stream_sink {
 	u8 spill[64];
 	/* while the spill buffer is handed out: the error that output gets */
 	int spill_err;
+
+	enum sink_format format;
+	/* sink_write() has been called */
+	bool fed;
+
+	/* gzip */
+	z_stream zs;
+	bool zs_ready;
+	bool member_done;
 };
 
 static int sink_blk_flush(struct stream_sink *s)
@@ -194,8 +204,65 @@ static int sink_raw_write(struct stream_sink *s, const u8 *buf, size_t len)
 	return 0;
 }
 
+static int sink_gzip_start(struct stream_sink *s)
+{
+	int r;
+
+	s->zs.zalloc = gzalloc;
+	s->zs.zfree = gzfree;
+	/* 16 + window bits: zlib parses the gzip header and checks the trailer */
+	r = inflateInit2(&s->zs, 16 + MAX_WBITS);
+	if (r != Z_OK) {
+		log_err("sink: inflateInit2() returned %d\n", r);
+		return -EINVAL;
+	}
+	s->zs_ready = true;
+
+	return 0;
+}
+
+static int sink_gzip_write(struct stream_sink *s, const u8 *buf, size_t len)
+{
+	size_t avail, made;
+	void *p;
+	int r, ret;
+
+	s->zs.next_in = (u8 *)buf;
+	s->zs.avail_in = len;
+	do {
+		/* more input after the end of a member starts the next one */
+		if (s->member_done) {
+			inflateReset(&s->zs);
+			s->member_done = false;
+		}
+		ret = sink_reserve(s, UINT_MAX, &p, &avail);
+		if (ret)
+			return ret;
+		s->zs.next_out = p;
+		s->zs.avail_out = avail;
+		r = inflate(&s->zs, Z_NO_FLUSH);
+		made = avail - s->zs.avail_out;
+		ret = sink_commit(s, p, made);
+		if (ret)
+			return ret;
+		if (r == Z_STREAM_END) {
+			s->member_done = true;
+		} else if (r != Z_OK && r != Z_BUF_ERROR) {
+			log_err("sink: gzip: %s\n",
+				s->zs.msg ? s->zs.msg : "inflate() failed");
+			return -EINVAL;
+		}
+		schedule();
+		/* a full output buffer may hide more output */
+	} while (s->zs.avail_in || (!s->zs.avail_out && !s->member_done));
+
+	return 0;
+}
+
 static void sink_free(struct stream_sink *s)
 {
+	if (CONFIG_IS_ENABLED(STREAM_SINK_GZIP) && s->zs_ready)
+		inflateEnd(&s->zs);
 	free(s->wbuf);
 	free(s);
 }
@@ -378,18 +445,85 @@ struct stream_sink *sink_to_mem(ulong addr, ulong size)
 	return s;
 }
 
+int sink_format_parse(const char *name)
+{
+	if (!strcmp(name, "none"))
+		return SINK_RAW;
+	if (CONFIG_IS_ENABLED(STREAM_SINK_GZIP) && !strcmp(name, "gz"))
+		return SINK_GZIP;
+
+	return -EINVAL;
+}
+
+int sink_set_format(struct stream_sink *s, enum sink_format format)
+{
+	if (s->fed || s->format != SINK_RAW) {
+		log_err("sink: the format can only be set before the first write\n");
+		return -EBUSY;
+	}
+
+	switch (format) {
+	case SINK_RAW:
+		return 0;
+	case SINK_GZIP:
+		if (!CONFIG_IS_ENABLED(STREAM_SINK_GZIP))
+			break;
+		s->format = format;
+		return sink_gzip_start(s);
+	}
+	log_err("sink: format %d is not supported\n", format);
+
+	return -EINVAL;
+}
+
+static int sink_decode(struct stream_sink *s, const u8 *buf, size_t len)
+{
+	switch (s->format) {
+	case SINK_RAW:
+		return sink_raw_write(s, buf, len);
+	case SINK_GZIP:
+		if (CONFIG_IS_ENABLED(STREAM_SINK_GZIP))
+			return sink_gzip_write(s, buf, len);
+		break;
+	}
+
+	return -EINVAL;
+}
+
 int sink_write(struct stream_sink *s, const void *buf, size_t len)
 {
-	if (!s->err)
-		s->err = sink_raw_write(s, buf, len);
+	const u8 *p = buf;
+	size_t n;
+
+	s->fed = true;
+	/* zlib counts its input in 32 bits */
+	while (!s->err && len) {
+		n = min_t(size_t, len, SZ_1G);
+		s->err = sink_decode(s, p, n);
+		p += n;
+		len -= n;
+	}
 
 	return s->err;
 }
 
+/* A compressed stream must not stop inside a member or frame. */
+static int sink_check_end(struct stream_sink *s)
+{
+	if (s->format == SINK_GZIP && !s->member_done) {
+		log_err("sink: gzip stream is truncated\n");
+		return -EINVAL;
+	}
+
+	return 0;
+}
+
 int sink_finish(struct stream_sink *s, u64 *outlen)
 {
 	int ret = s->err;
 
+	if (!ret)
+		ret = sink_check_end(s);
 	if (!ret && s->dev)
 		ret = sink_blk_flush(s);
 	if (outlen)
diff --git a/test/lib/stream_sink.c b/test/lib/stream_sink.c
index 7364c7ff3e2..0d674bc7b8f 100644
--- a/test/lib/stream_sink.c
+++ b/test/lib/stream_sink.c
@@ -18,6 +18,40 @@
 DECLARE_GLOBAL_DATA_PTR;
 
 #define DATA_LEN	3000
+/* the vectors below hold this: 256 bytes of fill(.., 4), then zeroes */
+#define VEC_LEN		4000
+#define VEC_FILLED	256
+
+/* gzip -9 -n */
+static const u8 vec_gz[] = {
+	0x1f, 0x8b, 0x08, 0x00, 0x00, 0x00, 0x00, 0x00, 0x02, 0x03, 0x63, 0x90,
+	0x4c, 0xfb, 0x5d, 0xaf, 0x3f, 0xa1, 0x69, 0xaa, 0x93, 0xb7, 0x6b, 0xe5,
+	0x5c, 0xf1, 0xf4, 0xa7, 0x5b, 0x27, 0x37, 0x34, 0x6a, 0x9e, 0xfa, 0x2c,
+	0x50, 0xe5, 0xcc, 0x1f, 0xdb, 0x75, 0xfc, 0xc5, 0xe3, 0x6b, 0x1f, 0x3e,
+	0xdb, 0x17, 0x97, 0xa5, 0x84, 0x9d, 0xb2, 0xf4, 0x70, 0x13, 0xe6, 0x4b,
+	0xe4, 0x9b, 0xe4, 0x75, 0xf4, 0xcf, 0x14, 0x7e, 0xd3, 0x5b, 0x1a, 0x91,
+	0x76, 0xd7, 0xe7, 0x1d, 0x17, 0x32, 0x3f, 0xa8, 0xa5, 0xb2, 0xeb, 0xf2,
+	0xf9, 0xd6, 0xb3, 0xbe, 0x3d, 0x8c, 0xc5, 0xc1, 0xbd, 0x3f, 0x3e, 0xfd,
+	0xbc, 0xf3, 0xcf, 0xd6, 0x62, 0xa3, 0x91, 0xea, 0xba, 0xfa, 0x78, 0x3b,
+	0xc9, 0xdd, 0x57, 0x26, 0x4d, 0xca, 0x62, 0xe6, 0xe8, 0x2c, 0xbc, 0x33,
+	0xa9, 0x65, 0xce, 0x73, 0xa9, 0xe9, 0x39, 0x2a, 0x5a, 0x8b, 0x16, 0x2e,
+	0x8e, 0xf5, 0xed, 0x7a, 0xd4, 0x79, 0x84, 0xff, 0xe5, 0x2a, 0xe3, 0x6a,
+	0xf5, 0x5e, 0x06, 0x2e, 0x6e, 0xc7, 0xd3, 0x66, 0x49, 0xb6, 0xea, 0x87,
+	0x8a, 0x03, 0x45, 0x9b, 0xef, 0xf8, 0xb9, 0x7e, 0xd4, 0x2a, 0xe1, 0x2e,
+	0xb4, 0x5e, 0xa0, 0x94, 0x10, 0x62, 0xa4, 0x72, 0x9f, 0x69, 0xff, 0xd1,
+	0xc4, 0x8d, 0x35, 0x97, 0xbf, 0xf2, 0xa5, 0xbe, 0x0b, 0x91, 0x31, 0x60,
+	0x5f, 0x25, 0xf1, 0x75, 0xa6, 0x2a, 0xdf, 0xac, 0x55, 0x76, 0xe6, 0x0c,
+	0x0d, 0xa7, 0x24, 0xdf, 0xab, 0xec, 0x8f, 0x3d, 0x34, 0xe3, 0x78, 0xfe,
+	0xa5, 0xeb, 0xed, 0x37, 0x16, 0x4f, 0x5c, 0x13, 0x7d, 0x71, 0xf1, 0xae,
+	0x8b, 0x3b, 0x22, 0x26, 0x1f, 0x79, 0x96, 0x74, 0xea, 0x9c, 0xd3, 0xb4,
+	0xa5, 0x1b, 0x7e, 0x66, 0x7f, 0x31, 0xd4, 0x31, 0x98, 0xb2, 0x37, 0x4a,
+	0xe0, 0xd0, 0xce, 0xfe, 0x13, 0x8a, 0xcb, 0xbd, 0x94, 0x3a, 0xff, 0xe9,
+	0x5b, 0x4c, 0x3d, 0x5e, 0x98, 0xf5, 0xfa, 0xfb, 0x5f, 0x19, 0xaf, 0xfe,
+	0x74, 0x83, 0xd0, 0x32, 0x86, 0x51, 0x30, 0x0a, 0x46, 0xc1, 0x28, 0x18,
+	0x05, 0xa3, 0x60, 0x14, 0x8c, 0x82, 0x51, 0x30, 0x0a, 0x46, 0xc1, 0x28,
+	0x18, 0x05, 0xa3, 0x60, 0x10, 0x00, 0x00, 0x2b, 0x50, 0xc4, 0x76, 0xa0,
+	0x0f, 0x00, 0x00,
+};
 
 /* No two blocks of the data are alike, so that a misplaced one shows. */
 static void fill(u8 *buf, size_t len, unsigned int seed)
@@ -260,18 +294,166 @@ static int sink_mem_run(struct unit_test_state *uts, ulong addr)
 	return 0;
 }
 
-static int lib_test_sink_mem(struct unit_test_state *uts)
+/* Run @run on all of RAM in LMB, with nothing reserved, at 4 MiB into it. */
+static int with_lmb(struct unit_test_state *uts,
+		    int (*run)(struct unit_test_state *uts, ulong addr))
 {
-	ulong addr = gd->ram_base + SZ_4M;
 	struct lmb store;
 	int ret;
 
 	ut_assertok(lmb_push(&store));
 	ret = lmb_add(gd->ram_base, gd->ram_size);
 	if (!ret)
-		ret = sink_mem_run(uts, addr);
+		ret = run(uts, gd->ram_base + SZ_4M);
 	lmb_pop(&store);
 
 	return ret;
 }
+
+static int lib_test_sink_mem(struct unit_test_state *uts)
+{
+	return with_lmb(uts, sink_mem_run);
+}
 LIB_TEST(lib_test_sink_mem, UTF_CONSOLE);
+
+/* Check that @out holds the data of the vectors @times over. */
+static int check_vec(struct unit_test_state *uts, const u8 *out, int times)
+{
+	u8 head[VEC_FILLED];
+
+	fill(head, sizeof(head), 4);
+	while (times--) {
+		ut_asserteq_mem(head, out, VEC_FILLED);
+		ut_assert(!memchr_inv(out + VEC_FILLED, 0, VEC_LEN - VEC_FILLED));
+		out += VEC_LEN;
+	}
+
+	return 0;
+}
+
+/*
+ * Decode @vec of @len bytes into memory at @addr: whole, in pieces of 1 and
+ * 7 bytes, twice in a row as two members or frames, into too little room,
+ * cut short, with a byte near its end or its last byte changed, and up to
+ * reserved memory.
+ */
+static int sink_decode_run(struct unit_test_state *uts, ulong addr,
+			   enum sink_format format, const u8 *vec, size_t len)
+{
+	static const size_t pieces[] = { 1, 7, 0 };
+	u8 bad[512], *out;
+	struct stream_sink *s;
+	phys_addr_t noov;
+	u64 outlen;
+	int i;
+
+	ut_assert(len <= sizeof(bad));
+	out = map_sysmem(addr, 2 * VEC_LEN);
+
+	for (i = 0; i < ARRAY_SIZE(pieces); i++) {
+		memset(out, 0xff, 2 * VEC_LEN);
+		s = sink_to_mem(addr, 2 * VEC_LEN);
+		ut_assertnonnull(s);
+		ut_assertok(sink_set_format(s, format));
+		ut_assertok(feed(s, vec, len, pieces[i] ?: len));
+		ut_assertok(feed(s, vec, len, pieces[i] ?: len));
+		ut_assertok(sink_finish(s, &outlen));
+		ut_asserteq(2 * VEC_LEN, outlen);
+		ut_assertok(check_vec(uts, out, 2));
+	}
+
+	/* the output must fit */
+	s = sink_to_mem(addr, VEC_LEN - 1);
+	ut_assertnonnull(s);
+	ut_assertok(sink_set_format(s, format));
+	ut_asserteq(-ENOSPC, feed(s, vec, len, len));
+	ut_asserteq(-ENOSPC, sink_finish(s, NULL));
+
+	/* a stream cut short */
+	s = sink_to_mem(addr, VEC_LEN);
+	ut_assertnonnull(s);
+	ut_assertok(sink_set_format(s, format));
+	ut_assertok(feed(s, vec, len - 4, len - 4));
+	ut_asserteq(-EINVAL, sink_finish(s, NULL));
+
+	/*
+	 * a changed byte near the end, and the last byte: the gzip length or
+	 * the zstd checksum
+	 */
+	for (i = 1; i <= 5; i += 4) {
+		memcpy(bad, vec, len);
+		bad[len - i] ^= 1;
+		s = sink_to_mem(addr, VEC_LEN);
+		ut_assertnonnull(s);
+		ut_assertok(sink_set_format(s, format));
+		feed(s, bad, len, len);
+		ut_asserteq(-EINVAL, sink_finish(s, NULL));
+	}
+
+	/* the format cannot change once the data flows */
+	s = sink_to_mem(addr, VEC_LEN);
+	ut_assertnonnull(s);
+	ut_assertok(feed(s, vec, 1, 1));
+	ut_asserteq(-EBUSY, sink_set_format(s, format));
+	sink_abort(s);
+
+	/* output that ends right where LMB_NOOVERWRITE memory begins */
+	noov = addr + SZ_64K + VEC_LEN;
+	ut_assertok(lmb_alloc_mem(LMB_MEM_ALLOC_ADDR, 0, &noov, SZ_4K,
+				  LMB_NOOVERWRITE));
+	s = sink_to_mem(addr + SZ_64K, SZ_1M);
+	ut_assertnonnull(s);
+	ut_assertok(sink_set_format(s, format));
+	ut_assertok(feed(s, vec, len, len));
+	ut_assertok(sink_finish(s, &outlen));
+	ut_asserteq(VEC_LEN, outlen);
+
+	/* ... and with one byte less room */
+	s = sink_to_mem(addr + SZ_64K + 1, SZ_1M);
+	ut_assertnonnull(s);
+	ut_assertok(sink_set_format(s, format));
+	ut_asserteq(-EFAULT, feed(s, vec, len, len));
+	ut_asserteq(-EFAULT, sink_finish(s, NULL));
+	ut_assertok(lmb_free(noov, SZ_4K, LMB_NOOVERWRITE));
+
+	unmap_sysmem(out);
+
+	return 0;
+}
+
+static int sink_gzip_run(struct unit_test_state *uts, ulong addr)
+{
+	struct blk_desc *desc;
+	struct stream_sink *s;
+	u8 back[ALIGN(VEC_LEN, 512)];
+	u64 outlen;
+
+	ut_asserteq(SINK_GZIP, sink_format_parse("gz"));
+	ut_asserteq(SINK_RAW, sink_format_parse("none"));
+	ut_asserteq(-EINVAL, sink_format_parse("gzip"));
+	ut_assertok(sink_decode_run(uts, addr, SINK_GZIP, vec_gz,
+				    sizeof(vec_gz)));
+
+	/* through a 1 KiB write buffer onto "log" */
+	ut_assertok(setup_partitions(uts, &desc));
+	s = sink_to_blk(desc, 56, 16, 1024);
+	ut_assertnonnull(s);
+	ut_assertok(sink_set_format(s, SINK_GZIP));
+	ut_assertok(feed(s, vec_gz, sizeof(vec_gz), 7));
+	ut_assertok(sink_finish(s, &outlen));
+	ut_asserteq(VEC_LEN, outlen);
+	ut_asserteq(DIV_ROUND_UP(VEC_LEN, 512),
+		    blk_dread(desc, 56, DIV_ROUND_UP(VEC_LEN, 512), back));
+	ut_assertok(check_vec(uts, back, 1));
+
+	return 0;
+}
+
+static int lib_test_sink_gzip(struct unit_test_state *uts)
+{
+	if (!CONFIG_IS_ENABLED(STREAM_SINK_GZIP))
+		return -EAGAIN;
+
+	return with_lmb(uts, sink_gzip_run);
+}
+LIB_TEST(lib_test_sink_gzip, UTF_DM | UTF_SCAN_FDT | UTF_CONSOLE);

-- 
2.43.0

