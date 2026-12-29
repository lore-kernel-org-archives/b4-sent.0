From: pikammmmm <email@pikammmmm.xyz>
Date: Tue, 29 Dec 2026 14:03:38 +0100
Subject: [PATCH] rtla: Fix hang on broken CPU lists
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-rtla-cpu-list-v1-1-a2e02fefbb5c@pikammmmm.xyz>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWM0QrCMAxFf2Xk2cBSdDB/RXxou+gis46kG8LYv
 6/Vx3O552xgrMIG12YD5VVMPqkAnRqIo09PRhkKg2tdR871qHnyGOcFJ7GMXUuBLi7QuScozqz
 8kO+vd7v/2Zbw4phrpD6CN8agPsWxTm9vmRX2/QAJUNI7igAAAA==
X-Change-ID: 20261229-rtla-cpu-list-601b152b1491
To: Steven Rostedt <rostedt@goodmis.org>, Tomas Glozar <tglozar@redhat.com>
Cc: linux-trace-kernel@vger.kernel.org, linux-kernel@vger.kernel.org, 
 pikammmmm <email@pikammmmm.xyz>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798549417; l=2426;
 i=email@pikammmmm.xyz; s=20261228; h=from:subject:message-id;
 bh=+PTh4D0PhJxg27TIRmrRt+LoEPKa6b9C4fNPPqr4HK0=;
 b=3XnG+ZUnqQbqL13zHtJHVzEYZKCiyI9oA0qA0XdVHthRu4PgW2QlZmxO6RGRZh0v0u/bDUaqs
 a2KdVg+8+eEC1h7yb9D6KE7reztItrTd07PajWyvGbr7XbtBsQ8qRs3
X-Developer-Key: i=email@pikammmmm.xyz; a=ed25519;
 pk=/P1UF5GXqUrPdFRlXEmlqr0QqSnViie0TzrSESC3Erk=
X-Endpoint-Received: by B4 Relay for email@pikammmmm.xyz/20261228 with auth_id=2029
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

rtla can hang when a CPU list has a space before a number:

  # rtla osnoise top -c "0, 1"

cpu_list_iterate() reads the 0 and saves it and gets to the space. atoi()
skips the space because it is unimportant to it and reads the 1. But the
loop after it only moves past digits so the position never changes and
the same CPU is read again and again.

The same happens with a space in a range like "0- 3" and with the -H
option.

Check for a digit before reading a number and reject the list if there
is none.

Found with Claude Code which also wrote the first version of the fix and
the unit test lines. Tested with and without the patch using the command
above and the unit test.

Fixes: b1696371d865 ("rtla: Helper functions for rtla")
Signed-off-by: pikammmmm <email@pikammmmm.xyz>
---
 tools/tracing/rtla/src/utils.c        | 4 ++++
 tools/tracing/rtla/tests/unit/utils.c | 2 ++
 2 files changed, 6 insertions(+)

diff --git a/tools/tracing/rtla/src/utils.c b/tools/tracing/rtla/src/utils.c
index 5d91c9151..f8b8bacef 100644
--- a/tools/tracing/rtla/src/utils.c
+++ b/tools/tracing/rtla/src/utils.c
@@ -121,6 +121,8 @@ int cpu_list_iterate(const char *cpu_list, int (*callback)(int, void *), void *d
 	int i, cpu, end_cpu, count = 0, retval;
 
 	for (p = cpu_list; *p && *p != '\n'; ) {
+		if (!isdigit(*p))
+			return -1;
 		cpu = atoi(p);
 		if (cpu < 0 || (!cpu && *p != '0'))
 			return -1;
@@ -129,6 +131,8 @@ int cpu_list_iterate(const char *cpu_list, int (*callback)(int, void *), void *d
 			p++;
 		if (*p == '-') {
 			p++;
+			if (!isdigit(*p))
+				return -1;
 			end_cpu = atoi(p);
 			if (end_cpu < cpu || (!end_cpu && *p != '0'))
 				return -1;
diff --git a/tools/tracing/rtla/tests/unit/utils.c b/tools/tracing/rtla/tests/unit/utils.c
index cdd84ff89..f3d9fe4ce 100644
--- a/tools/tracing/rtla/tests/unit/utils.c
+++ b/tools/tracing/rtla/tests/unit/utils.c
@@ -133,6 +133,8 @@ START_TEST(test_parse_cpu_set)
 	ck_assert_int_eq(parse_cpu_set("-1", &set), 1);
 	ck_assert_int_eq(parse_cpu_set("abc", &set), 1);
 	ck_assert_int_eq(parse_cpu_set("9999", &set), 1);
+	ck_assert_int_eq(parse_cpu_set("0, 1", &set), 1);
+	ck_assert_int_eq(parse_cpu_set("0- 3", &set), 1);
 }
 END_TEST
 

---
base-commit: a79543c10b2022bbe6bc557a4c2f945f3b959e9e
change-id: 20261229-rtla-cpu-list-601b152b1491

Best regards,
--  
pikammmmm <email@pikammmmm.xyz>

