From: Alireza Haghdoost <haghdoost@uber.com>
Date: Sat, 19 Dec 2026 19:36:10 -0800
Subject: [PATCH 1/5] perf util: Add minimal protobuf wire writer for pprof
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-data-pprof-v1-1-c5c33b07f64d@uber.com>
References: <20261219-perf-data-pprof-v1-0-c5c33b07f64d@uber.com>
In-Reply-To: <20261219-perf-data-pprof-v1-0-c5c33b07f64d@uber.com>
To: Arnaldo Carvalho de Melo <acme@kernel.org>, 
 Namhyung Kim <namhyung@kernel.org>
Cc: Peter Zijlstra <peterz@infradead.org>, Ingo Molnar <mingo@redhat.com>, 
 Mark Rutland <mark.rutland@arm.com>, 
 Alexander Shishkin <alexander.shishkin@linux.intel.com>, 
 Jiri Olsa <jolsa@kernel.org>, Ian Rogers <irogers@google.com>, 
 Adrian Hunter <adrian.hunter@intel.com>, 
 James Clark <james.clark@linaro.org>, linux-perf-users@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Alireza Haghdoost <haghdoost@uber.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=openpgp-sha256; l=8521; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=YhGF53O84A1yOHaxozSBU2OEkvf+JIRozyuhS1mFXb8=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJ042JOOHXyYaiC071aeMo4v5+pelfsDlj0sMV
 oajY6pfV/KJAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCaydONhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAthIKw//U2xPZuOII4PQ0vpa1AqBa0kNheMZUYA
 BJ9uyneuns8rHNBQM+da0ngQjpLq4WbQu/LfqTs5KC60LlVV/ck3d96owX5MvrSXmt71e1L8gO2
 Lv1E8qBtWsEfToc1Ltt+MkEdn0dmNxF+dAEZFYR5VcWF65XII4ERjDpUP4vvRGDZqitnRNWGoV5
 cet6W0CfkOWjTfe5g1/32FPm7PDOweYpzV+5kisf8i8f1AZZvioR6/W1rdOspu7Q0Q32+UFRVKS
 U1wEdwQX8cP+LXi+amTgGbcem/msc9c0b1IMzEyNibGvoPB1A+mhWc0oHSqktVXOMaEi+EbR0kO
 ZMCKMxF3i5qrX4lX9tJaM8gynEASUJTNZavBis1neKSg35ETTdI739KTkAzDQ8kZlcs7+thXfZW
 Jflr/6LmbCuqjEgfC7qNIrdrhU3qRcPH0+raVye646MJ4EJqsnNTdZUIEDx33t4bAaH/XjxV2tR
 F/aRKuJbTpa27iNlpBrNMwsZci74Nuv5qDfvjTCDs+aTCNw6wf17jfLZXXE7CmA+50BGIlHqqca
 X8ywvac2TPRn5Q7nQPJW9phGKf2TuxIXeDl0eAcTm6f+qzh4EBaKOOfggTvJKH8jGUWx0j8l077
 qEINpW/sh2rTiKQgtbScWLgH961E/5mgHGxugjn0tG7X9Zjvl3ME=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add a small, self-contained protobuf3 wire writer and streaming zlib
gzip helper in tools/perf/util/pprof-proto.{h,c} to support exporting
gzipped google/pprof (profile.proto) without adding libprotobuf,
libprotobuf-c, or protoc build dependencies.

Implements only the two wire types needed by profile.proto (varint and
length-delimited), proto3 scalar default omission, 10-byte
two's-complement negative int64 encoding, explicit empty-string writing
for string_table[0], packed repeated varint fields, submessage framing,
overflow-checked buffer growth, and chunked gzip streaming via zlib
when HAVE_ZLIB_SUPPORT is enabled.

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 tools/perf/util/Build         |   1 +
 tools/perf/util/pprof-proto.c | 229 ++++++++++++++++++++++++++++++++++++++++++
 tools/perf/util/pprof-proto.h |  41 ++++++++
 3 files changed, 271 insertions(+)

diff --git a/tools/perf/util/Build b/tools/perf/util/Build
index 2c1f880c4c47..c0e5a25d4053 100644
--- a/tools/perf/util/Build
+++ b/tools/perf/util/Build
@@ -234,6 +234,7 @@ ifeq ($(CONFIG_LIBTRACEEVENT),y)
 endif
 
 perf-util-y += data-convert-json.o
+perf-util-y += pprof-proto.o
 
 perf-util-$(CONFIG_ZLIB) += zlib.o
 perf-util-$(CONFIG_LZMA) += lzma.o
diff --git a/tools/perf/util/pprof-proto.c b/tools/perf/util/pprof-proto.c
new file mode 100644
index 000000000000..2d7d4df17c0a
--- /dev/null
+++ b/tools/perf/util/pprof-proto.c
@@ -0,0 +1,229 @@
+// SPDX-License-Identifier: GPL-2.0
+#include <errno.h>
+#include <fcntl.h>
+#include <stdint.h>
+#include <stdlib.h>
+#include <string.h>
+#include <unistd.h>
+#ifdef HAVE_ZLIB_SUPPORT
+#include <zlib.h>
+#endif
+
+#include "debug.h"
+#include "pprof-proto.h"
+
+enum {
+	PPROF_WIRE_VARINT = 0,
+	PPROF_WIRE_LEN    = 2,
+};
+
+void pprof_buf__init(struct pprof_buf *buf)
+{
+	memset(buf, 0, sizeof(*buf));
+}
+
+void pprof_buf__reset(struct pprof_buf *buf)
+{
+	buf->len = 0;
+	buf->err = 0;
+}
+
+void pprof_buf__exit(struct pprof_buf *buf)
+{
+	free(buf->data);
+	memset(buf, 0, sizeof(*buf));
+}
+
+static int pprof_buf__reserve(struct pprof_buf *buf, size_t extra)
+{
+	size_t need, new_cap;
+	u8 *new_data;
+
+	if (buf->err)
+		return buf->err;
+	if (extra > SIZE_MAX - buf->len)
+		return buf->err = -ENOMEM;
+
+	need = buf->len + extra;
+	if (need <= buf->cap)
+		return 0;
+
+	new_cap = buf->cap ? buf->cap : 256;
+	while (new_cap < need) {
+		if (new_cap > SIZE_MAX / 2) {
+			new_cap = need;
+			break;
+		}
+		new_cap *= 2;
+	}
+
+	new_data = realloc(buf->data, new_cap);
+	if (!new_data)
+		return buf->err = -ENOMEM;
+
+	buf->data = new_data;
+	buf->cap = new_cap;
+	return 0;
+}
+
+int pprof_buf__write_varint(struct pprof_buf *buf, u64 val)
+{
+	if (pprof_buf__reserve(buf, 10))
+		return buf->err;
+
+	while (val >= 0x80) {
+		buf->data[buf->len++] = (u8)((val & 0x7f) | 0x80);
+		val >>= 7;
+	}
+	buf->data[buf->len++] = (u8)val;
+	return 0;
+}
+
+static int write_tag(struct pprof_buf *buf, u32 field, u32 wire_type)
+{
+	return pprof_buf__write_varint(buf, ((u64)field << 3) | wire_type);
+}
+
+int pprof_buf__write_uint64(struct pprof_buf *buf, u32 field, u64 val)
+{
+	if (!val || write_tag(buf, field, PPROF_WIRE_VARINT))
+		return buf->err;
+	return pprof_buf__write_varint(buf, val);
+}
+
+int pprof_buf__write_int64(struct pprof_buf *buf, u32 field, s64 val)
+{
+	/* Protobuf encodes negative int64 as a 10-byte two's-complement varint. */
+	return pprof_buf__write_uint64(buf, field, (u64)val);
+}
+
+static int write_len_delim(struct pprof_buf *buf, u32 field,
+			   const void *data, size_t len)
+{
+	if (write_tag(buf, field, PPROF_WIRE_LEN) ||
+	    pprof_buf__write_varint(buf, len))
+		return buf->err;
+
+	if (len) {
+		if (pprof_buf__reserve(buf, len))
+			return buf->err;
+		memcpy(buf->data + buf->len, data, len);
+		buf->len += len;
+	}
+	return 0;
+}
+
+int pprof_buf__write_string(struct pprof_buf *buf, u32 field, const char *str)
+{
+	if (!str)
+		str = "";
+	return write_len_delim(buf, field, str, strlen(str));
+}
+
+int pprof_buf__write_packed_uint64(struct pprof_buf *buf, u32 field,
+				   const u64 *vals, size_t count)
+{
+	struct pprof_buf tmp;
+	size_t i;
+	int ret;
+
+	if (!count)
+		return buf->err;
+
+	pprof_buf__init(&tmp);
+	for (i = 0; i < count && !tmp.err; i++)
+		pprof_buf__write_varint(&tmp, vals[i]);
+	ret = pprof_buf__write_submsg(buf, field, &tmp);
+	pprof_buf__exit(&tmp);
+	return ret;
+}
+
+int pprof_buf__write_submsg(struct pprof_buf *buf, u32 field,
+			    const struct pprof_buf *sub)
+{
+	if (sub->err)
+		return buf->err ? buf->err : (buf->err = sub->err);
+	return write_len_delim(buf, field, sub->data, sub->len);
+}
+
+#ifdef HAVE_ZLIB_SUPPORT
+int pprof_gz_open(struct pprof_gz_writer *w, const char *path, bool force)
+{
+	int fd, saved_errno;
+
+	memset(w, 0, sizeof(*w));
+
+	if (!strcmp(path, "-")) {
+		fd = dup(STDOUT_FILENO);
+		if (fd < 0) {
+			saved_errno = errno;
+			pr_err("Failed to duplicate stdout: %s\n",
+			       strerror(saved_errno));
+			return -saved_errno;
+		}
+	} else {
+		fd = open(path, O_CREAT | O_WRONLY | (force ? O_TRUNC : O_EXCL), 0666);
+		if (fd < 0) {
+			saved_errno = errno;
+			if (saved_errno == EEXIST)
+				pr_err("Output file exists. Use --force to overwrite it.\n");
+			else
+				pr_err("Error opening '%s': %s\n", path,
+				       strerror(saved_errno));
+			return -saved_errno;
+		}
+	}
+
+	w->gz = gzdopen(fd, "wb");
+	if (!w->gz) {
+		saved_errno = errno ? errno : ENOMEM;
+		close(fd);
+		pr_err("Error initializing gzip output stream.\n");
+		return -saved_errno;
+	}
+	return 0;
+}
+
+int pprof_gz_write_buf(struct pprof_gz_writer *w, struct pprof_buf *buf)
+{
+	size_t off = 0;
+
+	if (buf->err)
+		return buf->err;
+
+	while (off < buf->len) {
+		unsigned int chunk = (buf->len - off) > (1U << 20) ?
+				     (1U << 20) : (unsigned int)(buf->len - off);
+		int written = gzwrite(w->gz, buf->data + off, chunk);
+
+		if (written <= 0 || (unsigned int)written != chunk) {
+			int errnum = 0, saved_errno = errno;
+
+			pr_err("Error writing gzip stream: %s\n",
+			       gzerror(w->gz, &errnum));
+			return (errnum == Z_ERRNO && saved_errno) ? -saved_errno : -EIO;
+		}
+		off += chunk;
+	}
+
+	pprof_buf__reset(buf);
+	return 0;
+}
+
+int pprof_gz_close(struct pprof_gz_writer *w)
+{
+	int zret, saved_errno;
+
+	if (!w->gz)
+		return 0;
+
+	zret = gzclose(w->gz);
+	saved_errno = errno;
+	w->gz = NULL;
+	if (zret != Z_OK) {
+		pr_err("Error finalizing gzip stream (zlib err %d)\n", zret);
+		return (zret == Z_ERRNO && saved_errno) ? -saved_errno : -EIO;
+	}
+	return 0;
+}
+#endif /* HAVE_ZLIB_SUPPORT */
diff --git a/tools/perf/util/pprof-proto.h b/tools/perf/util/pprof-proto.h
new file mode 100644
index 000000000000..76a217511a34
--- /dev/null
+++ b/tools/perf/util/pprof-proto.h
@@ -0,0 +1,41 @@
+/* SPDX-License-Identifier: GPL-2.0 */
+#ifndef __PERF_PPROF_PROTO_H
+#define __PERF_PPROF_PROTO_H
+
+#include <linux/types.h>
+#include <stdbool.h>
+#include <stddef.h>
+
+struct pprof_buf {
+	u8     *data;
+	size_t	len;
+	size_t	cap;
+	int	err;
+};
+
+void pprof_buf__init(struct pprof_buf *buf);
+void pprof_buf__reset(struct pprof_buf *buf);
+void pprof_buf__exit(struct pprof_buf *buf);
+
+int pprof_buf__write_varint(struct pprof_buf *buf, u64 val);
+int pprof_buf__write_uint64(struct pprof_buf *buf, u32 field, u64 val);
+int pprof_buf__write_int64(struct pprof_buf *buf, u32 field, s64 val);
+/* Always writes the field even when empty (needed for string_table[0] == ""). */
+int pprof_buf__write_string(struct pprof_buf *buf, u32 field, const char *str);
+int pprof_buf__write_packed_uint64(struct pprof_buf *buf, u32 field,
+				   const u64 *vals, size_t count);
+/* Always writes the submessage record, including zero-length submessages. */
+int pprof_buf__write_submsg(struct pprof_buf *buf, u32 field,
+			    const struct pprof_buf *sub);
+
+#ifdef HAVE_ZLIB_SUPPORT
+struct pprof_gz_writer {
+	void *gz;
+};
+
+int pprof_gz_open(struct pprof_gz_writer *w, const char *path, bool force);
+int pprof_gz_write_buf(struct pprof_gz_writer *w, struct pprof_buf *buf);
+int pprof_gz_close(struct pprof_gz_writer *w);
+#endif /* HAVE_ZLIB_SUPPORT */
+
+#endif /* __PERF_PPROF_PROTO_H */

-- 
Git-157)

