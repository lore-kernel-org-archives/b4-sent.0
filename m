From: Alireza Haghdoost <haghdoost@uber.com>
Date: Sat, 19 Dec 2026 19:36:11 -0800
Subject: [PATCH 2/5] perf test: Add unit test for pprof protobuf wire
 writer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-data-pprof-v1-2-c5c33b07f64d@uber.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=8089; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=Jv0al1mzArmbe9x2UapCLhy8dW2I3neYV0O+IcYtC6s=;
 b=owEBiQJ2/ZANAwAIAVNlBDxl2ALYAcsmYgBrJ0428oQhdMxt+/fsoPFA67SRI4DJQM+uxNmlR
 UgwJTsn+8WJAk8EAAEIADkWIQS5+sFL3gX/8PrA0S1TZQQ8ZdgC2AUCaydONhsUgAAAAAAEAA5t
 YW51MiwyLjUrMS4xMiwwLDMACgkQU2UEPGXYAti8QQ//VjCBS/pG9CB9Wh3pqQG7ZMgV4INWxVt
 7YMUUEFLXrYV/Y44X4NWiMcF+9zf7Ysu34Wptq7xxg/SMuHS0cwnIrhF3mo4pdXsbub2TJAjSwO
 00BXDCeGSwoiyPqAXj61WF4HrJK47qWJJUaMLYDjZA+/u15bTkplomyLiDweRZBTdhjW3jYQgBX
 HWmpoAgXlXdD5ZYLWLIMHnt07uYNW7OUkSnGCBQ/vDxjFhu/E8md/Vf36uWwi+9VReq28sZOvSx
 QgqVfLm9VhRy/2TytEN5HyYErVrVZwJ3lq6ody73jyhrIx8AvtMEh7XjsJebTD//p/g4EdidlTN
 e8VMsHmwhEzabDHVti6x5vT7GVDCJ10w2QuO8eQ3EOwi5E7HXeMbHG+uzSBbKccYF0IE4NdKDFo
 sCGm4TYYZ61J9aRa19mq+D+sMx8IFD9z7JaQt+fMdmAw3AV2Y+GhJpX611Xv4LM2TsHkIPP70nq
 s+dtU+9oSkt8lngLXiSmoLF7vRcccfc3J1bm4bbZjZ40VEk7WV3drsEf5rVk/c8gF/SmzuqLsg5
 Y6qyGSSqZS2vcSZ0vTFW8m7OdAQQd6C6TnO7fcRueJf4r4BqdEMrirIjYWHr13ytzMxc02TDsK8
 qsYiFDrtWDTdEwah3wbqA2OzmfD+HjU+aoED2UBzjKypzs2FgH7k=
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add the `pprof_proto` unit test suite verifying varint encoding,
10-byte two's-complement negative int64 encoding, proto3 scalar default
omission, explicit string_table[0] == "" bytes (0x32 0x00), packed
repeated uint64/int64 fields, empty and non-empty submessage framing,
and gzip round-trip when built with zlib support.

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 tools/perf/tests/Build          |   1 +
 tools/perf/tests/builtin-test.c |   1 +
 tools/perf/tests/pprof-proto.c  | 216 ++++++++++++++++++++++++++++++++++++++++
 tools/perf/tests/tests.h        |   1 +
 4 files changed, 219 insertions(+)

diff --git a/tools/perf/tests/Build b/tools/perf/tests/Build
index ce36ee23a5e9..976686a46832 100644
--- a/tools/perf/tests/Build
+++ b/tools/perf/tests/Build
@@ -77,6 +77,7 @@ perf-test-y += tool_pmu.o
 perf-test-y += subcmd-help.o
 perf-test-y += kallsyms-split.o
 perf-test-y += namespaces.o
+perf-test-y += pprof-proto.o
 
 ifeq ($(SRCARCH),$(filter $(SRCARCH),x86 arm arm64 powerpc riscv))
 perf-test-$(CONFIG_DWARF_UNWIND) += dwarf-unwind.o
diff --git a/tools/perf/tests/builtin-test.c b/tools/perf/tests/builtin-test.c
index 26e608167d9f..328114581a0b 100644
--- a/tools/perf/tests/builtin-test.c
+++ b/tools/perf/tests/builtin-test.c
@@ -195,6 +195,7 @@ static struct test_suite *generic_tests[] = {
 	&suite__subcmd_help,
 	&suite__kallsyms_split,
 	&suite__namespaces,
+	&suite__pprof_proto,
 	NULL,
 };
 
diff --git a/tools/perf/tests/pprof-proto.c b/tools/perf/tests/pprof-proto.c
new file mode 100644
index 000000000000..e474c4ed808c
--- /dev/null
+++ b/tools/perf/tests/pprof-proto.c
@@ -0,0 +1,216 @@
+// SPDX-License-Identifier: GPL-2.0
+#include <linux/kernel.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <unistd.h>
+#ifdef HAVE_ZLIB_SUPPORT
+#include <zlib.h>
+#endif
+
+#include "tests.h"
+#include "util/pprof-proto.h"
+
+static int check_bytes(const char *label, const struct pprof_buf *buf,
+		       const u8 *expected, size_t expected_len)
+{
+	if (buf->err || buf->len != expected_len ||
+	    (expected_len && memcmp(buf->data, expected, expected_len) != 0)) {
+		pr_debug("%s: mismatch (err=%d len=%zu expected=%zu)\n",
+			 label, buf->err, buf->len, expected_len);
+		return TEST_FAIL;
+	}
+	return TEST_OK;
+}
+
+static int test__varint_and_scalars(struct test_suite *test __maybe_unused,
+				    int subtest __maybe_unused)
+{
+	struct pprof_buf buf;
+	static const u8 exp_varints[] = {
+		0x00, 0x01, 0x7f, 0x80, 0x01, 0xac, 0x02,
+		0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01,
+	};
+	static const u8 exp_neg1[] = {
+		0x08,
+		0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01,
+	};
+	static const u8 exp_bool[] = { 0x38, 0x01 };
+	int ret;
+
+	pprof_buf__init(&buf);
+
+	pprof_buf__write_varint(&buf, 0);
+	pprof_buf__write_varint(&buf, 1);
+	pprof_buf__write_varint(&buf, 127);
+	pprof_buf__write_varint(&buf, 128);
+	pprof_buf__write_varint(&buf, 300);
+	pprof_buf__write_varint(&buf, UINT64_MAX);
+	ret = check_bytes("varints", &buf, exp_varints, sizeof(exp_varints));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_int64(&buf, 1, -1);
+	ret = check_bytes("neg_int64", &buf, exp_neg1, sizeof(exp_neg1));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_uint64(&buf, 1, 0);
+	pprof_buf__write_int64(&buf, 2, 0);
+	ret = check_bytes("defaults_omitted", &buf, NULL, 0);
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_uint64(&buf, 7, 1);
+	ret = check_bytes("bool_true", &buf, exp_bool, sizeof(exp_bool));
+
+out:
+	pprof_buf__exit(&buf);
+	return ret;
+}
+
+static int test__string_table_and_packed(struct test_suite *test __maybe_unused,
+					 int subtest __maybe_unused)
+{
+	struct pprof_buf buf;
+	static const u8 exp_strings[] = {
+		0x32, 0x00,
+		0x32, 0x07, 's', 'a', 'm', 'p', 'l', 'e', 's',
+	};
+	static const u64 uvals[] = { 1, 150, 3 };
+	static const u8 exp_packed_u64[] = {
+		0x0a, 0x04, 0x01, 0x96, 0x01, 0x03,
+	};
+	static const s64 svals[] = { 42, -1 };
+	static const u8 exp_packed_s64[] = {
+		0x12, 0x0b, 0x2a,
+		0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0xff, 0x01,
+	};
+	int ret;
+
+	pprof_buf__init(&buf);
+
+	pprof_buf__write_string(&buf, 6, "");
+	pprof_buf__write_string(&buf, 6, "samples");
+	ret = check_bytes("string_table", &buf, exp_strings, sizeof(exp_strings));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_packed_uint64(&buf, 1, uvals, ARRAY_SIZE(uvals));
+	ret = check_bytes("packed_u64", &buf,
+			  exp_packed_u64, sizeof(exp_packed_u64));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_packed_uint64(&buf, 2, (const u64 *)svals,
+				       ARRAY_SIZE(svals));
+	ret = check_bytes("packed_s64", &buf,
+			  exp_packed_s64, sizeof(exp_packed_s64));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&buf);
+	pprof_buf__write_packed_uint64(&buf, 1, uvals, 0);
+	ret = check_bytes("packed_empty", &buf, NULL, 0);
+
+out:
+	pprof_buf__exit(&buf);
+	return ret;
+}
+
+static int test__submsg_and_gzip(struct test_suite *test __maybe_unused,
+				 int subtest __maybe_unused)
+{
+	struct pprof_buf outer, sub;
+	static const u8 exp_empty[] = { 0x0a, 0x00 };
+	static const u8 exp_submsg[] = { 0x0a, 0x04, 0x08, 0x01, 0x10, 0x02 };
+	int ret;
+
+	pprof_buf__init(&outer);
+	pprof_buf__init(&sub);
+
+	pprof_buf__write_submsg(&outer, 1, &sub);
+	ret = check_bytes("empty_submsg", &outer, exp_empty, sizeof(exp_empty));
+	if (ret != TEST_OK)
+		goto out;
+
+	pprof_buf__reset(&outer);
+	pprof_buf__write_int64(&sub, 1, 1);
+	pprof_buf__write_int64(&sub, 2, 2);
+	pprof_buf__write_submsg(&outer, 1, &sub);
+	ret = check_bytes("submsg", &outer, exp_submsg, sizeof(exp_submsg));
+	if (ret != TEST_OK)
+		goto out;
+
+#ifdef HAVE_ZLIB_SUPPORT
+	{
+		char path[] = "/tmp/__perf_test_pprof_proto.XXXXXX";
+		struct pprof_gz_writer w;
+		u8 magic[2] = {}, decoded[sizeof(exp_submsg) + 4] = {};
+		FILE *fp;
+		gzFile gz;
+		int fd, n;
+
+		fd = mkstemp(path);
+		if (fd < 0) {
+			ret = TEST_FAIL;
+			goto out;
+		}
+		close(fd);
+
+		if (pprof_gz_open(&w, path, true) < 0 ||
+		    pprof_gz_write_buf(&w, &outer) < 0 ||
+		    pprof_gz_close(&w) < 0) {
+			pprof_gz_close(&w);
+			unlink(path);
+			ret = TEST_FAIL;
+			goto out;
+		}
+
+		fp = fopen(path, "rb");
+		n = fp ? (int)fread(magic, 1, 2, fp) : 0;
+		if (fp)
+			fclose(fp);
+
+		gz = gzopen(path, "rb");
+		if (n != 2 || magic[0] != 0x1f || magic[1] != 0x8b || !gz) {
+			if (gz)
+				gzclose(gz);
+			unlink(path);
+			ret = TEST_FAIL;
+			goto out;
+		}
+
+		n = gzread(gz, decoded, sizeof(decoded));
+		gzclose(gz);
+		unlink(path);
+
+		if (n != (int)sizeof(exp_submsg) ||
+		    memcmp(decoded, exp_submsg, sizeof(exp_submsg)) != 0)
+			ret = TEST_FAIL;
+	}
+#endif
+
+out:
+	pprof_buf__exit(&sub);
+	pprof_buf__exit(&outer);
+	return ret;
+}
+
+static struct test_case tests__pprof_proto[] = {
+	TEST_CASE("varints and proto3 scalar defaults", varint_and_scalars),
+	TEST_CASE("string_table and packed repeated fields",
+		  string_table_and_packed),
+	TEST_CASE("submessage framing and gzip round-trip", submsg_and_gzip),
+	{	.name = NULL, }
+};
+
+struct test_suite suite__pprof_proto = {
+	.desc = "pprof protobuf wire encoder",
+	.test_cases = tests__pprof_proto,
+};
diff --git a/tools/perf/tests/tests.h b/tools/perf/tests/tests.h
index 1cef7de18183..4516f9349523 100644
--- a/tools/perf/tests/tests.h
+++ b/tools/perf/tests/tests.h
@@ -208,6 +208,7 @@ DECLARE_SUITE(uncore_event_sorting);
 DECLARE_SUITE(subcmd_help);
 DECLARE_SUITE(kallsyms_split);
 DECLARE_SUITE(namespaces);
+DECLARE_SUITE(pprof_proto);
 
 /*
  * PowerPC and S390 do not support creation of instruction breakpoints using the

-- 
Git-157)

