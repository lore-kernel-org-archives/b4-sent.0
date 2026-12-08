From: Miao Tianzhong <3514767322@qq.com>
Date: Tue, 08 Dec 2026 17:06:01 +0800
Subject: [PATCH v2 1/3] kunit: fix filter list parsing with a trailing
 comma
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-kunit-attr-v2-v2-1-f40884465e4c@qq.com>
References: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
In-Reply-To: <20261208-kunit-attr-v2-v2-0-f40884465e4c@qq.com>
To: David Gow <david@davidgow.net>, 
 Brendan Higgins <brendan.higgins@linux.dev>
Cc: linux-kselftest@vger.kernel.org, Shuah Khan <skhan@linuxfoundation.org>, 
 kunit-dev@googlegroups.com, Aveline Noir <jm5905938@gmail.com>, 
 Rae Moar <raemoar63@gmail.com>, linux-kernel@vger.kernel.org, 
 Miao Tianzhong <3514767322@qq.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796720760; l=3974;
 i=3514767322@qq.com; s=default; h=from:subject:message-id;
 bh=Y+2iAf7SuIti8toXxr4fWt01oQJaFFmTUxnoftTMT3s=;
 b=FigarAYjs3b1iNIhzH87EjZ1UV+Af7KQsRXwCh5DVj+EBv5ye096WCh8aWCO38fTF55kG9gvl
 ILEw4Kg7aMcA5OAvZ8+czOwsUyqZ91cemUJgusy67P8ygIlL0l9FYRP
X-Developer-Key: i=3514767322@qq.com; a=ed25519;
 pk=VaXiL+9MRiErF9XrJB+1t1IDrfFIVne11twJP7ImNgY=
X-Endpoint-Received: by B4 Relay for 3514767322@qq.com/default with auth_id=1791
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

kunit.filter= takes a comma separated list of attribute filters.  If the
list ends with a comma, e.g. "kunit.filter=speed=slow,", the empty last
segment was counted as an extra filter.  kunit_next_attr_filter() then
left the cursor at the start of the string instead of ending the list, so
the same filter got parsed and applied twice.

Only count segments that contain a filter, and end the list in
kunit_next_attr_filter() when only whitespace follows the last comma.
Also stop parsing on the first error since the cursor can now be NULL,
reject a non-empty list that has no filter in it, and reject a list that
was not fully consumed, e.g. "kunit.filter=speed=slow,,".

Fixes: 529534e8cba3 ("kunit: Add ability to filter attributes")
Signed-off-by: Miao Tianzhong <3514767322@qq.com>
---
 lib/kunit/attributes.c | 24 ++++++++++++++++++------
 lib/kunit/executor.c   | 20 ++++++++++++++++++--
 2 files changed, 36 insertions(+), 8 deletions(-)

diff --git a/lib/kunit/attributes.c b/lib/kunit/attributes.c
index 6d7a53af94a9..d430fa198bb0 100644
--- a/lib/kunit/attributes.c
+++ b/lib/kunit/attributes.c
@@ -8,6 +8,7 @@
 
 #include <kunit/test.h>
 #include <kunit/attributes.h>
+#include <linux/ctype.h>
 
 /* Options for printing attributes:
  * PRINT_ALWAYS - attribute is printed for every test case and suite if set
@@ -319,17 +320,21 @@ void kunit_print_attr(void *test_or_suite, bool is_test, unsigned int test_level
 
 int kunit_get_filter_count(char *input)
 {
-	int i, comma_index = 0, count = 0;
+	int i, count = 0;
+	bool has_content = false;
 
 	for (i = 0; input[i]; i++) {
 		if (input[i] == ',') {
-			if ((i - comma_index) > 1)
+			if (has_content)
 				count++;
-			comma_index = i;
+			has_content = false;
+		} else if (!isspace(input[i])) {
+			has_content = true;
 		}
 	}
-	if ((i - comma_index) > 0)
+	if (has_content)
 		count++;
+
 	return count;
 }
 
@@ -347,7 +352,7 @@ struct kunit_attr_filter kunit_next_attr_filter(char **filters, int *err)
 			op_index = i;
 		} else if (!comma_index && input[i] == ',') {
 			comma_index = i;
-		} else if (comma_index && input[i] != ' ') {
+		} else if (comma_index && !isspace(input[i])) {
 			new_start_index = i;
 			break;
 		}
@@ -383,7 +388,14 @@ struct kunit_attr_filter kunit_next_attr_filter(char **filters, int *err)
 	if (comma_index > 0) {
 		input[comma_index] = '\0';
 		filter.input = input + op_index;
-		input = input + new_start_index;
+		/*
+		 * Nothing but whitespace after the last comma: the filter
+		 * list ends here.
+		 */
+		if (new_start_index > comma_index)
+			input = input + new_start_index;
+		else
+			input = NULL;
 	} else {
 		filter.input = input + op_index;
 		input = NULL;
diff --git a/lib/kunit/executor.c b/lib/kunit/executor.c
index c798a02470d8..d52765978119 100644
--- a/lib/kunit/executor.c
+++ b/lib/kunit/executor.c
@@ -204,15 +204,31 @@ kunit_filter_suites(const struct kunit_suite_set *suite_set,
 	/* Parse attribute filters */
 	if (filters) {
 		filter_count = kunit_get_filter_count(filters);
+		if (!filter_count && *filters) {
+			*err = -EINVAL;
+			pr_err("kunit executor: invalid filter: %s\n", filters);
+			goto free_parsed_glob;
+		}
 		parsed_filters = kzalloc_objs(*parsed_filters, filter_count);
 		if (!parsed_filters) {
 			*err = -ENOMEM;
 			goto free_parsed_glob;
 		}
-		for (j = 0; j < filter_count; j++)
+		for (j = 0; j < filter_count; j++) {
 			parsed_filters[j] = kunit_next_attr_filter(&filters, err);
-		if (*err)
+			if (*err)
+				goto free_parsed_filters;
+		}
+
+		/*
+		 * kunit_get_filter_count() skips empty segments, so make sure
+		 * the parser consumed the whole list.
+		 */
+		if (filters) {
+			*err = -EINVAL;
+			pr_err("kunit executor: invalid filter: %s\n", filters);
 			goto free_parsed_filters;
+		}
 	}
 
 	for (i = 0; &suite_set->start[i] != suite_set->end; i++) {

-- 
2.56.1

