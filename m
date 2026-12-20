From: Alireza Haghdoost <haghdoost@uber.com>
Date: Sat, 19 Dec 2026 19:36:12 -0800
Subject: [PATCH 3/5] perf data: Add --to-pprof conversion support
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-data-pprof-v1-3-c5c33b07f64d@uber.com>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=30678; i=haghdoost@uber.com;
 h=from:subject:message-id; bh=W3UqhVqHdbdflJrEBbWEf1AKM6OCjmacMlVT1FDLnCc=;
 b=kA0DAAgBU2UEPGXYAtgByyZiAGsnTjejXcRLFx+e0Iv5SoJYo9ZyMvwi3RMNdCzTLkz2kq0GA
 4kCTwQAAQgAORYhBLn6wUveBf/w+sDRLVNlBDxl2ALYBQJrJ043GxSAAAAAAAQADm1hbnUyLDIu
 NSsxLjEyLDAsMwAKCRBTZQQ8ZdgC2GOJD/sGRT1IYkkufFmQoJIRi0CtlE8R6xbfKYHt6FCR31h
 5OeJSFtcgydl9g1trhkR7ZHyxQZruOMu6j1BQ0jN8ueuZLqsvDdzQbpSulIobSBKSpse+Q8w9jO
 UqqayqyB03xSKkqpZG9x8WiA3LtfHvJypis0NbBGtaydnyPoKaNAjtCy5iVxTUeSeI6tl0cbfSt
 rfmCPVeS6HGrfZg4umU2RNjuWr+4HB0ENuC4iBeiU/kTqpDlI/ccpqmjVE1Zo6sHVCxg9heXLOt
 0Q10tJBNR/L4XGZy5nlFicF01QRwZSP/1SVWigviLYBsjsoXgdx+hA5+nS7ITTi1IyXe5bXZonb
 JCTzInMOXMW7n+Z40Gb7MutekV/38Hujw7Nw1a/Zg9NqQpHRIt8YPSTxvrZjFE/nEh9HCKvwA0b
 3/YSbF68sNjzC794tgpLLTESw8VHzi5dzuG6KKPl8S4vBqmzFKxUSs5anPg+HLYDmNgCPnMcPMt
 i+3xWP0xlkVfHl/hylbWGCTdERCzglUiuoNKG5xMPRhE+ddb3tx9Hy7mRo3JsLMulnL0quTpbDL
 pVEiXto53/6qgE3JRtoI9r0p+rOdRB/DlYHN6QKeJBH5823pk4c6nDj3/IPcnzbN6k14mWLNLDr
 +PfMPkUuYgCNaJ6abxR4HeLgPxUug2QtUm2t3TW8xVA==
X-Developer-Key: i=haghdoost@uber.com; a=openpgp;
 fpr=B9FAC14BDE05FFF0FAC0D12D5365043C65D802D8
X-Endpoint-Received: by B4 Relay for haghdoost@uber.com/default with auth_id=764
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add `perf data convert --to-pprof=<output.pb.gz | ->` to export perf.data
directly to gzipped google/pprof (profile.proto) format using the
minimal protobuf wire writer and perf's existing zlib support (writing
gzip directly avoids external compression steps and matches standard
pprof consumers).

The converter deduplicates strings (keeping string_table[0] == ""),
Mapping entries (including ELF build IDs and `[vdso]` short names),
Function entries (deduplicated by demangled symbol name with dense 1..N
IDs), and Location entries. It resolves callchains in leaf-first order
(ORDER_CALLEE) for both frame pointer and DWARF call graphs with
fallback to sample->ip, skips dummy tracking events consistently across
file and pipe input, aggregates Sample counts and periods per unique
stack across active evsels, and streams records into gzip.

Supports pipe input (both explicit `-i -` and implicit FIFO stdin),
stdout output (`--to-pprof=-`), `--time`, `--force`, and `--symfs`,
rejects unsupported `--all`/`--tod` flags, unlinks partial outputs on
failure, and degrades cleanly under NO_ZLIB=1.

Signed-off-by: Alireza Haghdoost <haghdoost@uber.com>
---
 tools/perf/Documentation/perf-data.txt |   9 +
 tools/perf/builtin-data.c              |  25 +-
 tools/perf/util/Build                  |   1 +
 tools/perf/util/data-convert-pprof.c   | 875 +++++++++++++++++++++++++++++++++
 tools/perf/util/data-convert.h         |   5 +
 5 files changed, 911 insertions(+), 4 deletions(-)

diff --git a/tools/perf/Documentation/perf-data.txt b/tools/perf/Documentation/perf-data.txt
index 20f178d61ed7..d9cb496189fc 100644
--- a/tools/perf/Documentation/perf-data.txt
+++ b/tools/perf/Documentation/perf-data.txt
@@ -30,6 +30,15 @@ OPTIONS for 'convert'
 --to-json::
 	Triggers JSON conversion. Specify the JSON filename to output.
 
+--to-pprof::
+	Triggers gzipped pprof (google/pprof profile.proto) conversion. Specify
+	the output filename (typically ending in .pb.gz), or '-' to write the
+	gzip stream to stdout. Samples are deduplicated and aggregated by stack.
+	Not compatible with --all or --tod.
+
+--symfs=<directory>[,layout]::
+	Look for files with symbols relative to this directory.
+
 --tod::
 	Convert time to wall clock time.
 
diff --git a/tools/perf/builtin-data.c b/tools/perf/builtin-data.c
index 1dd73ed6bdcb..5ac83be59884 100644
--- a/tools/perf/builtin-data.c
+++ b/tools/perf/builtin-data.c
@@ -6,6 +6,7 @@
 #include "debug.h"
 #include <subcmd/parse-options.h>
 #include "data-convert.h"
+#include "util/symbol.h"
 #include "util/util.h"
 
 typedef int (*data_cmd_fn_t)(int argc, const char **argv);
@@ -30,6 +31,7 @@ static const char *data_usage[] = {
 
 static const char *to_json;
 static const char *to_ctf;
+static const char *to_pprof;
 static struct perf_data_convert_opts opts = {
 	.force = false,
 	.all = false,
@@ -41,6 +43,10 @@ static const struct option data_options[] = {
 		OPT_STRING('i', "input", &input_name, "file", "input file name"),
 		OPT_STRING(0, "to-json", &to_json, NULL, "Convert to JSON format"),
 		OPT_STRING(0, "to-ctf", &to_ctf, NULL, "Convert to CTF format"),
+		OPT_STRING(0, "to-pprof", &to_pprof, NULL,
+			   "Convert to gzipped pprof (profile.proto) format"),
+		OPT_CALLBACK(0, "symfs", NULL, "directory[,layout]", SYMFS_HELP,
+			     symbol__config_symfs),
 		OPT_BOOLEAN(0, "tod", &opts.tod, "Convert time to wall clock time"),
 		OPT_BOOLEAN('f', "force", &opts.force, "don't complain, do it"),
 		OPT_BOOLEAN(0, "all", &opts.all, "Convert all events"),
@@ -51,6 +57,7 @@ static const struct option data_options[] = {
 
 static int cmd_data_convert(int argc, const char **argv)
 {
+	int nr_formats;
 
 	argc = parse_options(argc, argv, data_options,
 			     data_usage, 0);
@@ -59,18 +66,28 @@ static int cmd_data_convert(int argc, const char **argv)
 		return -1;
 	}
 
-	if (to_json && to_ctf) {
-		pr_err("You cannot specify both --to-ctf and --to-json.\n");
+	nr_formats = !!to_json + !!to_ctf + !!to_pprof;
+	if (nr_formats > 1) {
+		pr_err("You can specify only one of --to-ctf, --to-json, or --to-pprof.\n");
 		return -1;
 	}
-	if (!to_json && !to_ctf) {
-		pr_err("You must specify one of --to-ctf or --to-json.\n");
+	if (nr_formats == 0) {
+		pr_err("You must specify one of --to-ctf, --to-json, or --to-pprof.\n");
 		return -1;
 	}
 
 	if (to_json)
 		return bt_convert__perf2json(input_name, to_json, &opts);
 
+	if (to_pprof) {
+#ifdef HAVE_ZLIB_SUPPORT
+		return bt_convert__perf2pprof(input_name, to_pprof, &opts);
+#else
+		pr_err("The pprof converter requires zlib support (built with NO_ZLIB=1).\n");
+		return -1;
+#endif
+	}
+
 	if (to_ctf) {
 #if defined(HAVE_BABELTRACE2_CTF_WRITER_SUPPORT) && defined(HAVE_LIBTRACEEVENT)
 		return bt_convert__perf2ctf(input_name, to_ctf, &opts);
diff --git a/tools/perf/util/Build b/tools/perf/util/Build
index c0e5a25d4053..e78ae958c44a 100644
--- a/tools/perf/util/Build
+++ b/tools/perf/util/Build
@@ -235,6 +235,7 @@ endif
 
 perf-util-y += data-convert-json.o
 perf-util-y += pprof-proto.o
+perf-util-$(CONFIG_ZLIB) += data-convert-pprof.o
 
 perf-util-$(CONFIG_ZLIB) += zlib.o
 perf-util-$(CONFIG_LZMA) += lzma.o
diff --git a/tools/perf/util/data-convert-pprof.c b/tools/perf/util/data-convert-pprof.c
new file mode 100644
index 000000000000..4e91e16dac2b
--- /dev/null
+++ b/tools/perf/util/data-convert-pprof.c
@@ -0,0 +1,875 @@
+// SPDX-License-Identifier: GPL-2.0
+#include <errno.h>
+#include <inttypes.h>
+#include <linux/err.h>
+#include <linux/kernel.h>
+#include <linux/zalloc.h>
+#include <stdio.h>
+#include <stdlib.h>
+#include <string.h>
+#include <sys/stat.h>
+#include <unistd.h>
+
+#include "build-id.h"
+#include "callchain.h"
+#include "data.h"
+#include "data-convert.h"
+#include "debug.h"
+#include "dso.h"
+#include "env.h"
+#include "event.h"
+#include "evlist.h"
+#include "evsel.h"
+#include "hashmap.h"
+#include "header.h"
+#include "machine.h"
+#include "map.h"
+#include "pprof-proto.h"
+#include "session.h"
+#include "symbol.h"
+#include "thread.h"
+#include "time-utils.h"
+#include "tool.h"
+#include "util.h"
+#include "vdso.h"
+
+/* Field numbers from google/pprof proto/profile.proto. */
+enum {
+	PPROF_PROFILE_SAMPLE_TYPE         = 1,
+	PPROF_PROFILE_SAMPLE              = 2,
+	PPROF_PROFILE_MAPPING             = 3,
+	PPROF_PROFILE_LOCATION            = 4,
+	PPROF_PROFILE_FUNCTION            = 5,
+	PPROF_PROFILE_STRING_TABLE        = 6,
+	PPROF_PROFILE_TIME_NANOS          = 9,
+	PPROF_PROFILE_DURATION_NANOS      = 10,
+	PPROF_PROFILE_PERIOD_TYPE         = 11,
+	PPROF_PROFILE_PERIOD              = 12,
+	PPROF_PROFILE_DEFAULT_SAMPLE_TYPE = 14,
+
+	PPROF_VALUETYPE_TYPE = 1,
+	PPROF_VALUETYPE_UNIT = 2,
+
+	PPROF_SAMPLE_LOCATION_ID = 1,
+	PPROF_SAMPLE_VALUE       = 2,
+
+	PPROF_MAPPING_ID            = 1,
+	PPROF_MAPPING_MEMORY_START  = 2,
+	PPROF_MAPPING_MEMORY_LIMIT  = 3,
+	PPROF_MAPPING_FILE_OFFSET   = 4,
+	PPROF_MAPPING_FILENAME      = 5,
+	PPROF_MAPPING_BUILD_ID      = 6,
+	PPROF_MAPPING_HAS_FUNCTIONS = 7,
+
+	PPROF_LOCATION_ID         = 1,
+	PPROF_LOCATION_MAPPING_ID = 2,
+	PPROF_LOCATION_ADDRESS    = 3,
+	PPROF_LOCATION_LINE       = 4,
+
+	PPROF_LINE_FUNCTION_ID = 1,
+
+	PPROF_FUNCTION_ID   = 1,
+	PPROF_FUNCTION_NAME = 2,
+};
+
+struct pprof_mapping {
+	u64  start;
+	u64  limit;
+	u64  pgoff;
+	s64  filename_idx;
+	s64  build_id_idx;
+	bool has_functions;
+};
+
+struct pprof_location {
+	u64 mapping_id;
+	u64 address;
+	u64 function_id;
+};
+
+struct pprof_sample {
+	u64   *loc_ids;
+	size_t nr_locs;
+	s64   *values;
+	size_t nr_values;
+};
+
+struct convert_pprof {
+	struct perf_tool	   tool;
+	struct perf_session       *session;
+	struct perf_time_interval *ptime_range;
+	int			   range_size, range_num;
+
+	struct hashmap		   str_map;
+	char			 **strings;
+	u64			  *str_func_id;
+	size_t			   nr_strings, cap_strings;
+
+	s64			  *func_names;
+	size_t			   nr_funcs, cap_funcs;
+
+	/* Hashmaps store 1-based indices into the flat tables below. */
+	struct hashmap		   mapping_map;
+	struct pprof_mapping	  *mappings;
+	size_t			   nr_mappings, cap_mappings;
+
+	struct hashmap		   loc_map;
+	struct pprof_location	  *locs;
+	size_t			   nr_locs, cap_locs;
+
+	struct hashmap		   sample_map;
+	struct pprof_sample	  *samples;
+	size_t			   nr_samples, cap_samples;
+
+	u64			  *stack_buf;
+	size_t			   stack_len, stack_cap;
+
+	u64			   min_time, max_time;
+	u64			   events_count, skipped;
+	int			   max_stack;
+	int			   err;
+};
+
+static inline u64 mix_u64(u64 h, u64 v)
+{
+	return h ^ (v + 0x9e3779b97f4a7c15ULL + (h << 6) + (h >> 2));
+}
+
+static size_t str_key_hash(long key, void *ctx __maybe_unused)
+{
+	return str_hash((const char *)key);
+}
+
+static bool str_key_equal(long k1, long k2, void *ctx __maybe_unused)
+{
+	return !strcmp((const char *)k1, (const char *)k2);
+}
+
+static size_t mapping_hash(long key, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_mapping *m = &c->mappings[(size_t)key - 1];
+	u64 h = mix_u64(0, m->start);
+
+	h = mix_u64(h, m->limit);
+	h = mix_u64(h, m->pgoff);
+	h = mix_u64(h, (u64)m->filename_idx);
+	return (size_t)mix_u64(h, (u64)m->build_id_idx);
+}
+
+static bool mapping_equal(long k1, long k2, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_mapping *a = &c->mappings[(size_t)k1 - 1];
+	const struct pprof_mapping *b = &c->mappings[(size_t)k2 - 1];
+
+	return a->start == b->start && a->limit == b->limit &&
+	       a->pgoff == b->pgoff && a->filename_idx == b->filename_idx &&
+	       a->build_id_idx == b->build_id_idx;
+}
+
+static size_t loc_hash(long key, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_location *l = &c->locs[(size_t)key - 1];
+	u64 h = mix_u64(0, l->mapping_id);
+
+	h = mix_u64(h, l->address);
+	return (size_t)mix_u64(h, l->function_id);
+}
+
+static bool loc_equal(long k1, long k2, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_location *a = &c->locs[(size_t)k1 - 1];
+	const struct pprof_location *b = &c->locs[(size_t)k2 - 1];
+
+	return a->mapping_id == b->mapping_id &&
+	       a->address == b->address &&
+	       a->function_id == b->function_id;
+}
+
+static size_t sample_hash(long key, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_sample *s = &c->samples[(size_t)key - 1];
+	u64 h = mix_u64(0, s->nr_locs);
+	size_t i;
+
+	for (i = 0; i < s->nr_locs; i++)
+		h = mix_u64(h, s->loc_ids[i]);
+	return (size_t)h;
+}
+
+static bool sample_equal(long k1, long k2, void *ctx)
+{
+	const struct convert_pprof *c = ctx;
+	const struct pprof_sample *a = &c->samples[(size_t)k1 - 1];
+	const struct pprof_sample *b = &c->samples[(size_t)k2 - 1];
+
+	return a->nr_locs == b->nr_locs &&
+	       !memcmp(a->loc_ids, b->loc_ids,
+		       a->nr_locs * sizeof(a->loc_ids[0]));
+}
+
+static int grow_array(struct convert_pprof *c, void **ptr, size_t *cap,
+		      size_t need, size_t elem_size)
+{
+	size_t new_cap;
+	void *new_ptr;
+
+	if (need <= *cap)
+		return 0;
+
+	new_cap = *cap ? *cap * 2 : 64;
+	while (new_cap < need)
+		new_cap *= 2;
+
+	new_ptr = realloc(*ptr, new_cap * elem_size);
+	if (!new_ptr)
+		return c->err = -ENOMEM;
+
+	*ptr = new_ptr;
+	*cap = new_cap;
+	return 0;
+}
+
+static s64 pprof_intern_str(struct convert_pprof *c, const char *str)
+{
+	long val = 0;
+	char *dup;
+	s64 idx;
+
+	if (!str || !*str)
+		return 0;
+	if (hashmap__find(&c->str_map, str, &val))
+		return (s64)val;
+
+	if (c->nr_strings + 1 > c->cap_strings) {
+		size_t new_cap = c->cap_strings ? c->cap_strings * 2 : 64;
+		char **new_strs = realloc(c->strings,
+					  new_cap * sizeof(c->strings[0]));
+		u64 *new_fids;
+
+		if (!new_strs) {
+			c->err = -ENOMEM;
+			return 0;
+		}
+		c->strings = new_strs;
+		new_fids = realloc(c->str_func_id,
+				   new_cap * sizeof(c->str_func_id[0]));
+		if (!new_fids) {
+			c->err = -ENOMEM;
+			return 0;
+		}
+		c->str_func_id = new_fids;
+		c->cap_strings = new_cap;
+	}
+
+	dup = strdup(str);
+	if (!dup) {
+		c->err = -ENOMEM;
+		return 0;
+	}
+
+	idx = (s64)c->nr_strings;
+	if (hashmap__add(&c->str_map, dup, (long)idx)) {
+		free(dup);
+		c->err = -ENOMEM;
+		return 0;
+	}
+
+	c->strings[c->nr_strings] = dup;
+	c->str_func_id[c->nr_strings] = 0;
+	c->nr_strings++;
+	return idx;
+}
+
+static u64 pprof_get_mapping(struct convert_pprof *c, struct map *map)
+{
+	struct pprof_mapping probe = {};
+	struct dso *dso;
+	char sbuild_id[SBUILD_ID_SIZE];
+	long found = 0;
+	u64 id;
+
+	if (!map)
+		return 0;
+
+	dso = map__dso(map);
+	probe.start = map__start(map);
+	probe.limit = map__end(map);
+	probe.pgoff = map__pgoff(map);
+
+	if (dso) {
+		const char *filename = dso__is_vdso(dso) ? dso__short_name(dso) :
+							   dso__long_name(dso);
+
+		if ((!filename || !*filename) && dso__kernel(dso))
+			filename = "[kernel.kallsyms]";
+		probe.filename_idx = pprof_intern_str(c, filename);
+		if (dso__has_build_id(dso)) {
+			build_id__snprintf(dso__bid(dso), sbuild_id,
+					   sizeof(sbuild_id));
+			probe.build_id_idx = pprof_intern_str(c, sbuild_id);
+		}
+	}
+	if (c->err || grow_array(c, (void **)&c->mappings, &c->cap_mappings,
+				 c->nr_mappings + 1, sizeof(c->mappings[0])))
+		return 0;
+
+	/* Stage probe in the next slot to look up by 1-based array index. */
+	id = c->nr_mappings + 1;
+	c->mappings[c->nr_mappings] = probe;
+	if (hashmap__find(&c->mapping_map, (long)id, &found))
+		return (u64)found;
+
+	if (hashmap__add(&c->mapping_map, (long)id, (long)id)) {
+		c->err = -ENOMEM;
+		return 0;
+	}
+	c->nr_mappings++;
+	return id;
+}
+
+static u64 pprof_get_location(struct convert_pprof *c, struct map *map,
+			      u64 ip, const struct symbol *sym)
+{
+	struct pprof_location probe = {};
+	long found = 0;
+	u64 id;
+
+	probe.mapping_id = pprof_get_mapping(c, map);
+	probe.address = ip;
+	if (sym && sym->name && *sym->name) {
+		s64 idx = pprof_intern_str(c, sym->name);
+
+		if (idx > 0 && !c->str_func_id[idx]) {
+			if (grow_array(c, (void **)&c->func_names, &c->cap_funcs,
+				       c->nr_funcs + 1, sizeof(c->func_names[0])))
+				return 0;
+			c->func_names[c->nr_funcs++] = idx;
+			c->str_func_id[idx] = c->nr_funcs;
+		}
+		if (idx > 0)
+			probe.function_id = c->str_func_id[idx];
+	}
+	if (c->err)
+		return 0;
+
+	if (probe.mapping_id && probe.function_id)
+		c->mappings[probe.mapping_id - 1].has_functions = true;
+
+	if (grow_array(c, (void **)&c->locs, &c->cap_locs,
+		       c->nr_locs + 1, sizeof(c->locs[0])))
+		return 0;
+
+	id = c->nr_locs + 1;
+	c->locs[c->nr_locs] = probe;
+	if (hashmap__find(&c->loc_map, (long)id, &found))
+		return (u64)found;
+
+	if (hashmap__add(&c->loc_map, (long)id, (long)id)) {
+		c->err = -ENOMEM;
+		return 0;
+	}
+	c->nr_locs++;
+	return id;
+}
+
+static int pprof_push_loc(struct convert_pprof *c, u64 loc_id)
+{
+	if (!loc_id)
+		return c->err;
+
+	if (grow_array(c, (void **)&c->stack_buf, &c->stack_cap,
+		       c->stack_len + 1, sizeof(c->stack_buf[0])))
+		return c->err;
+
+	c->stack_buf[c->stack_len++] = loc_id;
+	return 0;
+}
+
+static int pprof_callchain_cb(struct callchain_cursor_node *node, void *data)
+{
+	struct convert_pprof *c = data;
+	u64 loc_id = pprof_get_location(c, node->ms.map, node->ip, node->ms.sym);
+
+	return c->err ?: pprof_push_loc(c, loc_id);
+}
+
+static int pprof_record_sample(struct convert_pprof *c, int ev_idx, s64 period)
+{
+	struct pprof_sample *s;
+	size_t need_vals = (size_t)ev_idx + 2;
+	long found = 0;
+	u64 id;
+
+	if (grow_array(c, (void **)&c->samples, &c->cap_samples,
+		       c->nr_samples + 1, sizeof(c->samples[0])))
+		return c->err;
+
+	id = c->nr_samples + 1;
+	c->samples[c->nr_samples] = (struct pprof_sample){
+		.loc_ids = c->stack_buf,
+		.nr_locs = c->stack_len,
+	};
+
+	if (hashmap__find(&c->sample_map, (long)id, &found)) {
+		s = &c->samples[(size_t)found - 1];
+	} else {
+		s = &c->samples[c->nr_samples];
+		s->loc_ids = malloc(c->stack_len * sizeof(s->loc_ids[0]));
+		s->values = calloc(need_vals, sizeof(s->values[0]));
+		if (!s->loc_ids || !s->values) {
+			free(s->values);
+			free(s->loc_ids);
+			return -ENOMEM;
+		}
+		memcpy(s->loc_ids, c->stack_buf,
+		       c->stack_len * sizeof(s->loc_ids[0]));
+		s->nr_values = need_vals;
+		if (hashmap__add(&c->sample_map, (long)id, (long)id)) {
+			free(s->values);
+			free(s->loc_ids);
+			return -ENOMEM;
+		}
+		c->nr_samples++;
+	}
+
+	if (s->nr_values < need_vals) {
+		s64 *new_vals = realloc(s->values,
+					need_vals * sizeof(s->values[0]));
+		if (!new_vals)
+			return -ENOMEM;
+		memset(new_vals + s->nr_values, 0,
+		       (need_vals - s->nr_values) * sizeof(s->values[0]));
+		s->values = new_vals;
+		s->nr_values = need_vals;
+	}
+
+	s->values[0] += 1;
+	s->values[1 + ev_idx] += period;
+	return 0;
+}
+
+static int process_attr(const struct perf_tool *tool, union perf_event *event,
+			struct evlist **pevlist)
+{
+	int err = perf_event__process_attr(tool, event, pevlist);
+
+	if (!err && *pevlist) {
+		struct evsel *evsel = evlist__last(*pevlist);
+
+		callchain_param_setup(evlist__combined_sample_type(*pevlist),
+				      perf_session__e_machine(evsel__session(evsel), NULL));
+	}
+	return err;
+}
+
+static int process_sample_event(const struct perf_tool *tool,
+				union perf_event *event __maybe_unused,
+				struct perf_sample *sample,
+				struct machine *machine)
+{
+	struct convert_pprof *c = container_of(tool, struct convert_pprof, tool);
+	struct addr_location al;
+	int ret = 0;
+
+	if (evsel__is_dummy_event(sample->evsel))
+		return 0;
+
+	if (perf_time__ranges_skip_sample(c->ptime_range, c->range_num,
+					  sample->time)) {
+		c->skipped++;
+		return 0;
+	}
+
+	if (sample->time && sample->time != (u64)-1) {
+		if (!c->min_time || sample->time < c->min_time)
+			c->min_time = sample->time;
+		if (sample->time > c->max_time)
+			c->max_time = sample->time;
+	}
+
+	addr_location__init(&al);
+	if (machine__resolve(machine, &al, sample) < 0) {
+		c->skipped++;
+		goto out;
+	}
+
+	c->stack_len = 0;
+	ret = sample__for_each_callchain_node(al.thread, sample, c->max_stack,
+					      true, pprof_callchain_cb, c);
+	if (ret)
+		goto out;
+
+	if (!c->stack_len) {
+		u64 loc_id = pprof_get_location(c, al.map, sample->ip, al.sym);
+
+		ret = c->err ?: pprof_push_loc(c, loc_id);
+		if (ret)
+			goto out;
+	}
+
+	ret = pprof_record_sample(c, sample->evsel->core.idx,
+				  sample->period ? (s64)sample->period : 1);
+	if (!ret)
+		c->events_count++;
+
+out:
+	addr_location__exit(&al);
+	return ret;
+}
+
+static const char *evsel_pprof_unit(const struct evsel *evsel)
+{
+	if (evsel->core.attr.type == PERF_TYPE_SOFTWARE &&
+	    (evsel->core.attr.config == PERF_COUNT_SW_CPU_CLOCK ||
+	     evsel->core.attr.config == PERF_COUNT_SW_TASK_CLOCK))
+		return "nanoseconds";
+	return "count";
+}
+
+static void write_value_type(struct pprof_buf *outer, struct pprof_buf *sub,
+			     u32 field, s64 type_idx, s64 unit_idx)
+{
+	pprof_buf__reset(sub);
+	pprof_buf__write_int64(sub, PPROF_VALUETYPE_TYPE, type_idx);
+	pprof_buf__write_int64(sub, PPROF_VALUETYPE_UNIT, unit_idx);
+	pprof_buf__write_submsg(outer, field, sub);
+}
+
+static int flush_if_large(struct pprof_gz_writer *w, struct pprof_buf *buf)
+{
+	if (buf->len < 65536 && !buf->err)
+		return 0;
+	return pprof_gz_write_buf(w, buf);
+}
+
+static int serialize_profile(struct convert_pprof *c, struct pprof_gz_writer *w)
+{
+	struct pprof_buf outer, sub, line_buf;
+	struct perf_env *env = perf_session__env(c->session);
+	struct evlist *evlist = c->session->evlist;
+	struct evsel *evsel, *first_evsel = NULL;
+	int *active_idx = NULL;
+	s64 *val_row = NULL;
+	s64 samples_str, count_str, first_type = 0, first_unit = 0;
+	size_t i, j, nr_active = 0, nr_evlist = evlist__nr_entries(evlist);
+	int err = 0;
+
+	pprof_buf__init(&outer);
+	pprof_buf__init(&sub);
+	pprof_buf__init(&line_buf);
+
+	active_idx = calloc(nr_evlist ?: 1, sizeof(active_idx[0]));
+	val_row = calloc(nr_evlist + 1, sizeof(val_row[0]));
+	if (!active_idx || !val_row) {
+		err = -ENOMEM;
+		goto out;
+	}
+
+	samples_str = pprof_intern_str(c, "samples");
+	count_str = pprof_intern_str(c, "count");
+	write_value_type(&outer, &sub, PPROF_PROFILE_SAMPLE_TYPE,
+			 samples_str, count_str);
+
+	evlist__for_each_entry(evlist, evsel) {
+		const char *name;
+		s64 type_idx, unit_idx;
+
+		if (evsel__is_dummy_event(evsel))
+			continue;
+		name = evsel__name(evsel);
+		type_idx = pprof_intern_str(c, (name && *name) ? name : "event");
+		unit_idx = pprof_intern_str(c, evsel_pprof_unit(evsel));
+		write_value_type(&outer, &sub, PPROF_PROFILE_SAMPLE_TYPE,
+				 type_idx, unit_idx);
+		if (!nr_active) {
+			first_evsel = evsel;
+			first_type = type_idx;
+			first_unit = unit_idx;
+		}
+		active_idx[nr_active++] = evsel->core.idx;
+	}
+	if (c->err) {
+		err = c->err;
+		goto out;
+	}
+
+	for (i = 0; i < c->nr_samples; i++) {
+		const struct pprof_sample *s = &c->samples[i];
+
+		val_row[0] = s->values[0];
+		for (j = 0; j < nr_active; j++) {
+			size_t slot = (size_t)active_idx[j] + 1;
+
+			val_row[1 + j] = slot < s->nr_values ? s->values[slot] : 0;
+		}
+
+		pprof_buf__reset(&sub);
+		pprof_buf__write_packed_uint64(&sub, PPROF_SAMPLE_LOCATION_ID,
+					       s->loc_ids, s->nr_locs);
+		pprof_buf__write_packed_uint64(&sub, PPROF_SAMPLE_VALUE,
+					       (const u64 *)val_row,
+					       1 + nr_active);
+		pprof_buf__write_submsg(&outer, PPROF_PROFILE_SAMPLE, &sub);
+		err = flush_if_large(w, &outer);
+		if (err)
+			goto out;
+	}
+
+	for (i = 0; i < c->nr_mappings; i++) {
+		const struct pprof_mapping *m = &c->mappings[i];
+
+		pprof_buf__reset(&sub);
+		pprof_buf__write_uint64(&sub, PPROF_MAPPING_ID, i + 1);
+		pprof_buf__write_uint64(&sub, PPROF_MAPPING_MEMORY_START, m->start);
+		pprof_buf__write_uint64(&sub, PPROF_MAPPING_MEMORY_LIMIT, m->limit);
+		pprof_buf__write_uint64(&sub, PPROF_MAPPING_FILE_OFFSET, m->pgoff);
+		pprof_buf__write_int64(&sub, PPROF_MAPPING_FILENAME, m->filename_idx);
+		pprof_buf__write_int64(&sub, PPROF_MAPPING_BUILD_ID, m->build_id_idx);
+		pprof_buf__write_uint64(&sub, PPROF_MAPPING_HAS_FUNCTIONS, m->has_functions);
+		pprof_buf__write_submsg(&outer, PPROF_PROFILE_MAPPING, &sub);
+		err = flush_if_large(w, &outer);
+		if (err)
+			goto out;
+	}
+
+	for (i = 0; i < c->nr_locs; i++) {
+		const struct pprof_location *l = &c->locs[i];
+
+		pprof_buf__reset(&sub);
+		pprof_buf__write_uint64(&sub, PPROF_LOCATION_ID, i + 1);
+		pprof_buf__write_uint64(&sub, PPROF_LOCATION_MAPPING_ID, l->mapping_id);
+		pprof_buf__write_uint64(&sub, PPROF_LOCATION_ADDRESS, l->address);
+		if (l->function_id) {
+			pprof_buf__reset(&line_buf);
+			pprof_buf__write_uint64(&line_buf, PPROF_LINE_FUNCTION_ID,
+						l->function_id);
+			pprof_buf__write_submsg(&sub, PPROF_LOCATION_LINE, &line_buf);
+		}
+		pprof_buf__write_submsg(&outer, PPROF_PROFILE_LOCATION, &sub);
+		err = flush_if_large(w, &outer);
+		if (err)
+			goto out;
+	}
+
+	for (i = 0; i < c->nr_funcs; i++) {
+		pprof_buf__reset(&sub);
+		pprof_buf__write_uint64(&sub, PPROF_FUNCTION_ID, i + 1);
+		pprof_buf__write_int64(&sub, PPROF_FUNCTION_NAME, c->func_names[i]);
+		pprof_buf__write_submsg(&outer, PPROF_PROFILE_FUNCTION, &sub);
+		err = flush_if_large(w, &outer);
+		if (err)
+			goto out;
+	}
+
+	for (i = 0; i < c->nr_strings; i++) {
+		pprof_buf__write_string(&outer, PPROF_PROFILE_STRING_TABLE,
+					c->strings[i]);
+		err = flush_if_large(w, &outer);
+		if (err)
+			goto out;
+	}
+
+	if (env && env->clock.enabled && env->clock.tod_ns)
+		pprof_buf__write_int64(&outer, PPROF_PROFILE_TIME_NANOS,
+				       (s64)env->clock.tod_ns);
+	if (c->max_time > c->min_time)
+		pprof_buf__write_int64(&outer, PPROF_PROFILE_DURATION_NANOS,
+				       (s64)(c->max_time - c->min_time));
+	if (nr_active == 1) {
+		s64 period = (!first_evsel->core.attr.freq &&
+			      first_evsel->core.attr.sample_period) ?
+			     (s64)first_evsel->core.attr.sample_period : 0;
+
+		write_value_type(&outer, &sub, PPROF_PROFILE_PERIOD_TYPE,
+				 first_type, first_unit);
+		pprof_buf__write_int64(&outer, PPROF_PROFILE_PERIOD, period);
+	}
+	if (nr_active >= 1)
+		pprof_buf__write_int64(&outer, PPROF_PROFILE_DEFAULT_SAMPLE_TYPE,
+				       first_type);
+
+	err = pprof_gz_write_buf(w, &outer);
+
+out:
+	free(val_row);
+	free(active_idx);
+	pprof_buf__exit(&line_buf);
+	pprof_buf__exit(&sub);
+	pprof_buf__exit(&outer);
+	return err;
+}
+
+static int convert_pprof__init(struct convert_pprof *c)
+{
+	hashmap__init(&c->str_map, str_key_hash, str_key_equal, NULL);
+	hashmap__init(&c->mapping_map, mapping_hash, mapping_equal, c);
+	hashmap__init(&c->loc_map, loc_hash, loc_equal, c);
+	hashmap__init(&c->sample_map, sample_hash, sample_equal, c);
+
+	/* profile.proto requires string_table[0] == "". */
+	c->strings = calloc(64, sizeof(c->strings[0]));
+	c->str_func_id = calloc(64, sizeof(c->str_func_id[0]));
+	if (!c->strings || !c->str_func_id)
+		return -ENOMEM;
+	c->cap_strings = 64;
+
+	c->strings[0] = strdup("");
+	if (!c->strings[0])
+		return -ENOMEM;
+	c->nr_strings = 1;
+	c->max_stack = sysctl__max_stack();
+	return 0;
+}
+
+static void convert_pprof__exit(struct convert_pprof *c)
+{
+	size_t i;
+
+	hashmap__clear(&c->sample_map);
+	for (i = 0; i < c->nr_samples; i++) {
+		free(c->samples[i].loc_ids);
+		free(c->samples[i].values);
+	}
+	zfree(&c->samples);
+
+	hashmap__clear(&c->loc_map);
+	zfree(&c->locs);
+
+	hashmap__clear(&c->mapping_map);
+	zfree(&c->mappings);
+
+	hashmap__clear(&c->str_map);
+	for (i = 0; i < c->nr_strings; i++)
+		free(c->strings[i]);
+	zfree(&c->strings);
+	zfree(&c->str_func_id);
+	zfree(&c->func_names);
+
+	zfree(&c->stack_buf);
+	zfree(&c->ptime_range);
+}
+
+int bt_convert__perf2pprof(const char *_input_name, const char *output_name,
+			   struct perf_data_convert_opts *opts)
+{
+	struct convert_pprof c = {};
+	struct stat st;
+	struct perf_data data = {
+		.mode  = PERF_DATA_MODE_READ,
+		.force = opts->force,
+	};
+	struct pprof_gz_writer writer = {};
+	struct perf_session *session = NULL;
+	bool opened = false;
+	int ret = -1;
+
+	if (!_input_name || !*_input_name) {
+		if (!fstat(STDIN_FILENO, &st) && S_ISFIFO(st.st_mode))
+			_input_name = "-";
+		else
+			_input_name = "perf.data";
+	}
+	data.path = _input_name;
+
+	if (opts->all) {
+		pr_err("--all is not supported for pprof output.\n");
+		return -1;
+	}
+	if (opts->tod) {
+		pr_err("--tod is not supported for pprof output.\n");
+		return -1;
+	}
+
+	if (convert_pprof__init(&c) < 0)
+		goto err_exit;
+
+	perf_tool__init(&c.tool, /*ordered_events=*/true);
+	c.tool.sample         = process_sample_event;
+	c.tool.mmap           = perf_event__process_mmap;
+	c.tool.mmap2          = perf_event__process_mmap2;
+	c.tool.comm           = perf_event__process_comm;
+	c.tool.exit           = perf_event__process_exit;
+	c.tool.fork           = perf_event__process_fork;
+	c.tool.ksymbol        = perf_event__process_ksymbol;
+	c.tool.bpf            = perf_event__process_bpf;
+	c.tool.text_poke      = perf_event__process_text_poke;
+	c.tool.build_id       = perf_event__process_build_id;
+	c.tool.id_index       = perf_event__process_id_index;
+	c.tool.event_update   = perf_event__process_event_update;
+	c.tool.attr           = process_attr;
+	c.tool.feature        = perf_event__process_feature;
+	c.tool.ordering_requires_timestamps = true;
+
+	/* pprof Sample.location_id requires leaf-first (callee) order. */
+	callchain_param.order = ORDER_CALLEE;
+	callchain_param.order_set = true;
+	symbol_conf.use_callchain = true;
+	/* Match --to-json: omit DWARF inline frame expansion. */
+	symbol_conf.inline_name = false;
+
+	session = perf_session__new(&data, &c.tool);
+	if (IS_ERR(session)) {
+		pr_err("Error creating perf session!\n");
+		session = NULL;
+		goto err_exit;
+	}
+	c.session = session;
+
+	if (symbol__init(perf_session__env(session)) < 0) {
+		pr_err("Symbol init error!\n");
+		goto err_session;
+	}
+
+	callchain_param_setup(evlist__combined_sample_type(session->evlist),
+			      perf_session__e_machine(session, NULL));
+
+	if (opts->time_str &&
+	    perf_time__parse_for_ranges(opts->time_str, session,
+					&c.ptime_range, &c.range_size,
+					&c.range_num) < 0)
+		goto err_session;
+
+	if (pprof_gz_open(&writer, output_name, opts->force) < 0)
+		goto err_session;
+	opened = true;
+
+	ret = perf_session__process_events(session);
+	if (ret < 0 || c.err) {
+		ret = ret ?: c.err;
+		goto err_session;
+	}
+
+	ret = serialize_profile(&c, &writer);
+	if (ret < 0)
+		goto err_session;
+
+	ret = pprof_gz_close(&writer);
+	if (ret < 0)
+		goto err_session;
+
+	fprintf(stderr,
+		"[ perf data convert: Converted '%s' into pprof '%s' (%"
+		PRIu64 " samples -> %zu unique stacks) ]\n",
+		data.path, output_name, c.events_count, c.nr_samples);
+	if (c.skipped)
+		fprintf(stderr,
+			"[ perf data convert: Skipped %" PRIu64 " samples ]\n",
+			c.skipped);
+
+	ret = 0;
+
+err_session:
+	perf_session__delete(session);
+	if (writer.gz)
+		pprof_gz_close(&writer);
+	if (ret && opened && strcmp(output_name, "-") != 0)
+		unlink(output_name);
+err_exit:
+	convert_pprof__exit(&c);
+	return ret;
+}
diff --git a/tools/perf/util/data-convert.h b/tools/perf/util/data-convert.h
index a96240f15671..0b36bb7b194a 100644
--- a/tools/perf/util/data-convert.h
+++ b/tools/perf/util/data-convert.h
@@ -19,4 +19,9 @@ int bt_convert__perf2ctf(const char *input_name, const char *to_ctf,
 int bt_convert__perf2json(const char *input_name, const char *to_ctf,
 			 struct perf_data_convert_opts *opts);
 
+#ifdef HAVE_ZLIB_SUPPORT
+int bt_convert__perf2pprof(const char *input_name, const char *to_pprof,
+			   struct perf_data_convert_opts *opts);
+#endif /* HAVE_ZLIB_SUPPORT */
+
 #endif /* __DATA_CONVERT_H */

-- 
Git-157)

