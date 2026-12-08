From: Miao Tianzhong <3514767322@qq.com>
Date: Tue, 08 Dec 2026 17:06:03 +0800
Subject: [PATCH v2 3/3] kunit: add tests for the test attribute API
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-kunit-attr-v2-v2-3-f40884465e4c@qq.com>
References: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
In-Reply-To: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
To: David Gow <david@davidgow.net>, 
 Brendan Higgins <brendan.higgins@linux.dev>
Cc: linux-kselftest@vger.kernel.org, Shuah Khan <skhan@linuxfoundation.org>, 
 kunit-dev@googlegroups.com, Aveline Noir <jm5905938@gmail.com>, 
 Rae Moar <raemoar63@gmail.com>, linux-kernel@vger.kernel.org, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796720760; l=17419;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=utgSkGCpKa5A0zPyg9TZkEB6erUt4kRq+cOeS++r1Dk=;
 b=836JUVzCSmizwYUDOaLj8k1ylhFE8s/7R6o/7EIqGc1eRiHybtXnuMgz1xdF/0VQBzuAN1zSz
 TO8IQqqtM/2BdMDxya8+og9lXFdlSHBi85I/e65S0DqWDkOgcqiR91i
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Add parameterized unit tests for lib/kunit/attributes.c.  They cover
filter parsing, including the error paths and the trailing comma case,
and the speed, module and is_init attributes, including the fallback
from the test case to the suite to the default value.

The tests also cover the two bugs fixed by the previous patches: a
trailing comma in the filter list, and filtering on the module attribute
when a test case has no module name.  The new regression test in
executor_test.c checks that a malformed filter list is rejected instead
of passing a NULL cursor to kunit_next_attr_filter().

The executor tests in executor_test.c already cover the integration path
through kunit_filter_suites(); these tests add the missing unit level
coverage.

Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 lib/kunit/Makefile          |   1 +
 lib/kunit/attributes_test.c | 449 ++++++++++++++++++++++++++++++++++++++++++++
 lib/kunit/executor_test.c   |  55 ++++++
 3 files changed, 505 insertions(+)

diff --git a/lib/kunit/Makefile b/lib/kunit/Makefile
index 204e02b10eba..90fb2305772a 100644
--- a/lib/kunit/Makefile
+++ b/lib/kunit/Makefile
@@ -29,6 +29,7 @@ obj-$(CONFIG_KUNIT_TEST) +=		backtrace-suppression-test.o
 ifeq ($(CONFIG_KUNIT_TEST),y)
 obj-$(CONFIG_KUNIT_TEST) +=		string-stream-test.o
 obj-$(CONFIG_KUNIT_TEST) +=		assert_test.o
+obj-$(CONFIG_KUNIT_TEST) +=		attributes_test.o
 endif
 
 obj-$(CONFIG_KUNIT_EXAMPLE_TEST) +=	kunit-example-test.o
diff --git a/lib/kunit/attributes_test.c b/lib/kunit/attributes_test.c
new file mode 100644
index 000000000000..5fbb5c2cb1b3
--- /dev/null
+++ b/lib/kunit/attributes_test.c
@@ -0,0 +1,449 @@
+// SPDX-License-Identifier: GPL-2.0
+/*
+ * KUnit tests for the test attribute API.
+ */
+
+#include <kunit/test.h>
+#include <kunit/attributes.h>
+#include <linux/bitops.h>
+#include <linux/string.h>
+
+#define ATTR_BUF_SIZE 64
+
+static void dummy_test(struct kunit *test)
+{
+}
+
+/* Attribute filtering never runs the test cases, only their attributes. */
+static struct kunit_case plain_cases[] = {
+	{ .name = "plain", .run_case = dummy_test },
+	{}
+};
+
+static int parse_filter(char *input, struct kunit_attr_filter *filter)
+{
+	char *cursor = input;
+	int err = 0;
+
+	*filter = kunit_next_attr_filter(&cursor, &err);
+	return err;
+}
+
+static void free_filtered_suite(struct kunit_suite *suite)
+{
+	if (!suite || IS_ERR(suite))
+		return;
+
+	kfree(suite->test_cases);
+	kfree(suite);
+}
+
+struct count_case {
+	const char *input;
+	int expected;
+};
+
+static const struct count_case count_cases[] = {
+	{ "speed=slow", 1 },
+	{ "speed>slow,module=foo", 2 },
+	{ "speed>slow, module=foo,is_init=true", 3 },
+	{ "", 0 },
+	{ "speed=slow,", 1 },
+	{ "speed=slow,module=foo,", 2 },
+	{ ",", 0 },
+	{ "speed=slow,\t", 1 },
+	{ "speed=slow,\t,", 1 },
+};
+
+static void count_desc(const struct count_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s -> %d", param->input, param->expected);
+}
+
+KUNIT_ARRAY_PARAM(count, count_cases, count_desc);
+
+static void filter_count_test(struct kunit *test)
+{
+	const struct count_case *param = test->param_value;
+	char buf[ATTR_BUF_SIZE];
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->input, sizeof(buf));
+	KUNIT_EXPECT_EQ(test, kunit_get_filter_count(buf), param->expected);
+}
+
+struct parse_case {
+	const char *input;
+	const char *name;
+	const char *value;
+};
+
+static const struct parse_case parse_cases[] = {
+	{ "speed>slow", "speed", ">slow" },
+	{ "module!=dummy", "module", "!=dummy" },
+	{ "is_init=true", "is_init", "=true" },
+	{ "speed=slow, module=foo", "speed", "=slow" },
+};
+
+static void parse_desc(const struct parse_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s", param->input);
+}
+
+KUNIT_ARRAY_PARAM(parse, parse_cases, parse_desc);
+
+static void parse_filter_test(struct kunit *test)
+{
+	const struct parse_case *param = test->param_value;
+	struct kunit_attr_filter filter;
+	char buf[ATTR_BUF_SIZE];
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->input, sizeof(buf));
+
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+	KUNIT_EXPECT_STREQ(test, kunit_attr_filter_name(filter), param->name);
+	KUNIT_EXPECT_STREQ(test, filter.input, param->value);
+}
+
+struct iterate_case {
+	const char *input;
+	int count;
+	const char *names[3];
+};
+
+static const struct iterate_case iterate_cases[] = {
+	{ "speed=slow,module=foo", 2, { "speed", "module" } },
+	{ "speed=slow,", 1, { "speed" } },
+	{ "speed=slow, module=foo,is_init=true", 3, { "speed", "module", "is_init" } },
+};
+
+static void iterate_desc(const struct iterate_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s", param->input);
+}
+
+KUNIT_ARRAY_PARAM(iterate, iterate_cases, iterate_desc);
+
+static void parse_multiple_test(struct kunit *test)
+{
+	const struct iterate_case *param = test->param_value;
+	struct kunit_attr_filter filter;
+	char buf[ATTR_BUF_SIZE];
+	char *cursor = buf;
+	int i;
+	int err = 0;
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->input, sizeof(buf));
+
+	for (i = 0; i < param->count; i++) {
+		filter = kunit_next_attr_filter(&cursor, &err);
+		KUNIT_ASSERT_EQ_MSG(test, err, 0, "filter %d of %s", i, param->input);
+		KUNIT_ASSERT_NOT_NULL(test, filter.attr);
+		KUNIT_EXPECT_STREQ(test, kunit_attr_filter_name(filter), param->names[i]);
+	}
+
+	KUNIT_EXPECT_NULL(test, cursor);
+}
+
+struct error_case {
+	const char *input;
+};
+
+static const struct error_case parse_error_cases[] = {
+	{ "speed" },
+	{ "=slow" },
+	{ "foobar=1" },
+	{ "," },
+};
+
+static void error_desc(const struct error_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s", param->input);
+}
+
+KUNIT_ARRAY_PARAM(parse_error, parse_error_cases, error_desc);
+
+static void parse_error_test(struct kunit *test)
+{
+	const struct error_case *param = test->param_value;
+	struct kunit_attr_filter filter;
+	char buf[ATTR_BUF_SIZE];
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->input, sizeof(buf));
+
+	KUNIT_EXPECT_EQ(test, parse_filter(buf, &filter), -EINVAL);
+	KUNIT_EXPECT_NULL(test, filter.attr);
+}
+
+struct speed_case {
+	const char *filter;
+	enum kunit_speed case_speed[2];
+	enum kunit_speed suite_speed;
+	int expected;
+};
+
+static const struct speed_case speed_cases[] = {
+	{ "speed=slow", { KUNIT_SPEED_SLOW, KUNIT_SPEED_NORMAL }, KUNIT_SPEED_UNSET, 0x1 },
+	{ "speed>slow", { KUNIT_SPEED_SLOW, KUNIT_SPEED_NORMAL }, KUNIT_SPEED_UNSET, 0x2 },
+	{ "speed<=slow", { KUNIT_SPEED_SLOW, KUNIT_SPEED_NORMAL }, KUNIT_SPEED_UNSET, 0x1 },
+	/* Fallback to the attribute default value. */
+	{ "speed=normal", { KUNIT_SPEED_UNSET, KUNIT_SPEED_UNSET }, KUNIT_SPEED_UNSET, 0x3 },
+	/* Fallback to the suite value. */
+	{ "speed=slow", { KUNIT_SPEED_UNSET, KUNIT_SPEED_UNSET }, KUNIT_SPEED_SLOW, 0x3 },
+	/* The test case value overrides the suite value. */
+	{ "speed=normal", { KUNIT_SPEED_SLOW, KUNIT_SPEED_NORMAL }, KUNIT_SPEED_SLOW, 0x2 },
+	{ "speed=very_slow", { KUNIT_SPEED_SLOW, KUNIT_SPEED_NORMAL }, KUNIT_SPEED_UNSET, 0x0 },
+};
+
+static void speed_desc(const struct speed_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s (case %d/%d, suite %d)",
+		 param->filter, param->case_speed[0], param->case_speed[1],
+		 param->suite_speed);
+}
+
+KUNIT_ARRAY_PARAM(speed, speed_cases, speed_desc);
+
+static void filter_speed_test(struct kunit *test)
+{
+	const struct speed_case *param = test->param_value;
+	struct kunit_case cases[] = {
+		{ .name = "case0", .run_case = dummy_test, .attr.speed = param->case_speed[0] },
+		{ .name = "case1", .run_case = dummy_test, .attr.speed = param->case_speed[1] },
+		{}
+	};
+	struct kunit_suite suite = {
+		.name = "fake",
+		.test_cases = cases,
+		.attr.speed = param->suite_speed,
+	};
+	struct kunit_attr_filter filter;
+	struct kunit_suite *result;
+	char buf[ATTR_BUF_SIZE];
+	int i;
+	int kept = 0;
+	int err = 0;
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->filter, sizeof(buf));
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+
+	result = kunit_filter_attr_tests(&suite, filter, NULL, &err);
+	KUNIT_ASSERT_EQ(test, err, 0);
+
+	if (!param->expected) {
+		KUNIT_EXPECT_NULL(test, result);
+		return;
+	}
+
+	KUNIT_ASSERT_NOT_NULL(test, result);
+	KUNIT_EXPECT_EQ(test, kunit_suite_num_test_cases(result),
+			(size_t)hweight32(param->expected));
+
+	for (i = 0; i < 2; i++) {
+		if (!(param->expected & (1 << i)))
+			continue;
+		KUNIT_EXPECT_STREQ(test, result->test_cases[kept++].name, cases[i].name);
+	}
+
+	free_filtered_suite(result);
+}
+
+struct module_case {
+	const char *filter;
+	const char *case_module[2];
+	int expected;
+	const char *desc;
+};
+
+static const struct module_case module_cases[] = {
+	{ "module=foo", { "foo", "foo" }, 2, "both cases match" },
+	{ "module=bar", { "foo", "foo" }, 0, "no case matches" },
+	{ "module=foo", { "foo", "bar" }, 1, "one case matches" },
+	{ "module=foo", { "foo", NULL }, 2, "suite value fallback" },
+	{ "module=foo", { NULL, NULL }, 0, "default value fallback" },
+};
+
+static void module_desc(const struct module_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s", param->desc);
+}
+
+KUNIT_ARRAY_PARAM(module, module_cases, module_desc);
+
+static void filter_module_test(struct kunit *test)
+{
+	const struct module_case *param = test->param_value;
+	struct kunit_case cases[] = {
+		{ .name = "case0", .run_case = dummy_test,
+		  .module_name = (char *)param->case_module[0] },
+		{ .name = "case1", .run_case = dummy_test,
+		  .module_name = (char *)param->case_module[1] },
+		{}
+	};
+	struct kunit_suite suite = { .name = "fake", .test_cases = cases };
+	struct kunit_attr_filter filter;
+	struct kunit_suite *result;
+	char buf[ATTR_BUF_SIZE];
+	int err = 0;
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->filter, sizeof(buf));
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+
+	result = kunit_filter_attr_tests(&suite, filter, NULL, &err);
+	KUNIT_ASSERT_EQ(test, err, 0);
+
+	if (!param->expected) {
+		KUNIT_EXPECT_NULL(test, result);
+		return;
+	}
+
+	KUNIT_ASSERT_NOT_NULL(test, result);
+	KUNIT_EXPECT_EQ(test, kunit_suite_num_test_cases(result),
+			(size_t)param->expected);
+
+	free_filtered_suite(result);
+}
+
+struct is_init_case {
+	const char *filter;
+	bool is_init;
+	int expected;
+};
+
+static const struct is_init_case is_init_cases[] = {
+	{ "is_init=true", true, 1 },
+	{ "is_init=true", false, 0 },
+	{ "is_init=false", false, 1 },
+};
+
+static void is_init_desc(const struct is_init_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s (is_init=%s)",
+		 param->filter, param->is_init ? "true" : "false");
+}
+
+KUNIT_ARRAY_PARAM(is_init, is_init_cases, is_init_desc);
+
+static void filter_is_init_test(struct kunit *test)
+{
+	const struct is_init_case *param = test->param_value;
+	struct kunit_suite suite = {
+		.name = "fake",
+		.test_cases = plain_cases,
+		.is_init = param->is_init,
+	};
+	struct kunit_attr_filter filter;
+	struct kunit_suite *result;
+	char buf[ATTR_BUF_SIZE];
+	int err = 0;
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->filter, sizeof(buf));
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+
+	result = kunit_filter_attr_tests(&suite, filter, NULL, &err);
+	KUNIT_ASSERT_EQ(test, err, 0);
+
+	if (!param->expected) {
+		KUNIT_EXPECT_NULL(test, result);
+		return;
+	}
+
+	KUNIT_ASSERT_NOT_NULL(test, result);
+	KUNIT_EXPECT_EQ(test, kunit_suite_num_test_cases(result), (size_t)1);
+
+	free_filtered_suite(result);
+}
+
+struct invalid_case {
+	const char *filter;
+};
+
+static const struct invalid_case invalid_cases[] = {
+	{ "speed=foobar" },
+	{ "module<foo" },
+	{ "is_init!true" },
+};
+
+static void invalid_desc(const struct invalid_case *param, char *desc)
+{
+	snprintf(desc, KUNIT_PARAM_DESC_SIZE, "%s", param->filter);
+}
+
+KUNIT_ARRAY_PARAM(invalid, invalid_cases, invalid_desc);
+
+static void filter_invalid_test(struct kunit *test)
+{
+	const struct invalid_case *param = test->param_value;
+	struct kunit_suite suite = { .name = "fake", .test_cases = plain_cases };
+	struct kunit_attr_filter filter;
+	struct kunit_suite *result;
+	char buf[ATTR_BUF_SIZE];
+	int err = 0;
+
+	KUNIT_ASSERT_NOT_NULL(test, param);
+	strscpy(buf, param->filter, sizeof(buf));
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+
+	result = kunit_filter_attr_tests(&suite, filter, NULL, &err);
+	KUNIT_EXPECT_EQ(test, err, -EINVAL);
+	KUNIT_EXPECT_NULL(test, result);
+}
+
+static void filter_action_skip_test(struct kunit *test)
+{
+	struct kunit_case cases[] = {
+		{ .name = "slow", .run_case = dummy_test, .attr.speed = KUNIT_SPEED_SLOW },
+		{ .name = "normal", .run_case = dummy_test, .attr.speed = KUNIT_SPEED_NORMAL },
+		{}
+	};
+	struct kunit_suite suite = { .name = "fake", .test_cases = cases };
+	struct kunit_attr_filter filter;
+	struct kunit_suite *result;
+	char buf[ATTR_BUF_SIZE];
+	int err = 0;
+
+	strscpy(buf, "speed=slow", sizeof(buf));
+	KUNIT_ASSERT_EQ(test, parse_filter(buf, &filter), 0);
+
+	result = kunit_filter_attr_tests(&suite, filter, "skip", &err);
+	KUNIT_ASSERT_EQ(test, err, 0);
+	KUNIT_ASSERT_NOT_NULL(test, result);
+
+	KUNIT_EXPECT_EQ(test, kunit_suite_num_test_cases(result), (size_t)2);
+	KUNIT_EXPECT_STREQ(test, result->test_cases[0].name, "slow");
+	KUNIT_EXPECT_EQ(test, result->test_cases[0].status, KUNIT_SUCCESS);
+	KUNIT_EXPECT_STREQ(test, result->test_cases[1].name, "normal");
+	KUNIT_EXPECT_EQ(test, result->test_cases[1].status, KUNIT_SKIPPED);
+	KUNIT_EXPECT_EQ(test, cases[1].status, KUNIT_SKIPPED);
+
+	free_filtered_suite(result);
+}
+
+static struct kunit_case attr_test_cases[] = {
+	KUNIT_CASE_PARAM(filter_count_test, count_gen_params),
+	KUNIT_CASE_PARAM(parse_filter_test, parse_gen_params),
+	KUNIT_CASE_PARAM(parse_multiple_test, iterate_gen_params),
+	KUNIT_CASE_PARAM(parse_error_test, parse_error_gen_params),
+	KUNIT_CASE_PARAM(filter_speed_test, speed_gen_params),
+	KUNIT_CASE_PARAM(filter_module_test, module_gen_params),
+	KUNIT_CASE_PARAM(filter_is_init_test, is_init_gen_params),
+	KUNIT_CASE_PARAM(filter_invalid_test, invalid_gen_params),
+	KUNIT_CASE(filter_action_skip_test),
+	{}
+};
+
+static struct kunit_suite attr_test_suite = {
+	.name = "kunit-attributes",
+	.test_cases = attr_test_cases,
+};
+
+kunit_test_suite(attr_test_suite);
+
+MODULE_DESCRIPTION("KUnit tests for the test attribute API");
+MODULE_LICENSE("GPL");
diff --git a/lib/kunit/executor_test.c b/lib/kunit/executor_test.c
index 4cb119ad8f64..742cf9edabac 100644
--- a/lib/kunit/executor_test.c
+++ b/lib/kunit/executor_test.c
@@ -235,6 +235,58 @@ static void filter_attr_skip_test(struct kunit *test)
 	KUNIT_EXPECT_FALSE(test, got.start[0]->test_cases[1].status);
 }
 
+static void filter_attr_invalid_list_test(struct kunit *test)
+{
+	struct kunit_suite *subsuite[2] = {NULL};
+	struct kunit_suite_set suite_set = {
+		.start = subsuite, .end = &subsuite[1],
+	};
+	struct kunit_suite_set got;
+	char filter[] = "speed,=";
+	int err = 0;
+
+	subsuite[0] = alloc_fake_suite(test, "suite", dummy_attr_test_cases);
+
+	got = kunit_filter_suites(&suite_set, NULL, filter, NULL, &err);
+	KUNIT_EXPECT_EQ(test, err, -EINVAL);
+	KUNIT_EXPECT_PTR_EQ(test, got.start, got.end);
+}
+
+static void filter_attr_extra_separator_test(struct kunit *test)
+{
+	struct kunit_suite *subsuite[2] = {NULL};
+	struct kunit_suite_set suite_set = {
+		.start = subsuite, .end = &subsuite[1],
+	};
+	struct kunit_suite_set got;
+	char filter[] = "speed=slow,,";
+	int err = 0;
+
+	subsuite[0] = alloc_fake_suite(test, "suite", dummy_attr_test_cases);
+
+	got = kunit_filter_suites(&suite_set, NULL, filter, NULL, &err);
+	KUNIT_EXPECT_EQ(test, err, -EINVAL);
+	KUNIT_EXPECT_PTR_EQ(test, got.start, got.end);
+}
+
+static void filter_attr_trailing_tab_test(struct kunit *test)
+{
+	struct kunit_suite *subsuite[2] = {NULL};
+	struct kunit_suite_set suite_set = {
+		.start = subsuite, .end = &subsuite[1],
+	};
+	struct kunit_suite_set got;
+	char filter[] = "speed=slow,\t";
+	int err = 0;
+
+	subsuite[0] = alloc_fake_suite(test, "suite", dummy_attr_test_cases);
+
+	got = kunit_filter_suites(&suite_set, NULL, filter, NULL, &err);
+	KUNIT_EXPECT_EQ(test, err, 0);
+	KUNIT_ASSERT_NOT_ERR_OR_NULL(test, got.start);
+	free_suite_set_at_end(test, &got);
+}
+
 static struct kunit_case executor_test_cases[] = {
 	KUNIT_CASE(parse_filter_test),
 	KUNIT_CASE(filter_suites_test),
@@ -244,6 +296,9 @@ static struct kunit_case executor_test_cases[] = {
 	KUNIT_CASE(filter_attr_test),
 	KUNIT_CASE(filter_attr_empty_test),
 	KUNIT_CASE(filter_attr_skip_test),
+	KUNIT_CASE(filter_attr_invalid_list_test),
+	KUNIT_CASE(filter_attr_extra_separator_test),
+	KUNIT_CASE(filter_attr_trailing_tab_test),
 	{}
 };
 

-- 
2.56.1

