From: Joseph Morse <still_@mailum.com>
Date: Sat, 02 Jan 2027 07:35:03 -0500
Subject: [PATCH] selftests/landlock: check EFAULT and EBADFD in syscall
 ordering tests
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20270102-selftests-landlock-base-v1-1-cbdcf62d9452@mailum.com>
X-B4-Tracking: v=1; b=H4sIAPbuOGsC/x3MQQqDMBBG4avIrDsQR7DSq5QuYvJbh4ZYMiKCe
 HeDy2/x3kGGojB6NQcVbGq65Ir20VCYff6CNVaTOHm61gkb0rTCVuPkc0xL+PHoDdz7HiHK6Ab
 pqNb/gkn3+/z+nOcFZ0/+m2kAAAA=
X-Change-ID: 20270102-selftests-landlock-base-6a6ecd2b0823
To: =?utf-8?q?Micka=C3=ABl_Sala=C3=BCn?= <mic@digikod.net>, 
 =?utf-8?q?G=C3=BCnther_Noack?= <gnoack@google.com>, 
 Shuah Khan <shuah@kernel.org>
Cc: linux-security-module@vger.kernel.org, linux-kselftest@vger.kernel.org, 
 Joseph Morse <still_@mailum.com>
X-Mailer: b4 0.14.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798893328; l=1899;
 i=still_@mailum.com; h=from:subject:message-id;
 bh=+hEA0WI/Kpa6Hk6/Ava8FUb7r/m29gP+Ruil8JLF3YY=;
 b=wfZdMK3VmvVObeNQ4BbT/Wzg19067M8SHTYzATb9f7d+9VBp7uGoAVs6c5ce+DUPLPIyXUo7G
 lM4RWGqm2oED4FiD3fHWrW/WAP1OpNhNH80ReW5esvxRUIZymujrbqW
X-Developer-Key: i=still_@mailum.com; a=ed25519;
 pk=d7bcGc+qnTDxWd1aJoR3V3NFdLQI+2CPCFcfY0+641o=
X-Endpoint-Received: by B4 Relay for still_@mailum.com/default with auth_id=2077
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Verify that landlock_create_ruleset() rejects a NULL ruleset_attr pointer
with EFAULT when given a valid size, and that landlock_add_rule() rejects
a non-ruleset file descriptor with EBADFD.

Signed-off-by: Joseph Morse <still_@mailum.com>
---
 tools/testing/selftests/landlock/base_test.c | 13 +++++++++++++
 1 file changed, 13 insertions(+)

diff --git a/tools/testing/selftests/landlock/base_test.c b/tools/testing/selftests/landlock/base_test.c
index 9a1d5b8aacb89a11f9d7f1778bc1806d32b8f341..f465bd70207f3a5645f6d0c829824bc7e6da7bb4 100644
--- a/tools/testing/selftests/landlock/base_test.c
+++ b/tools/testing/selftests/landlock/base_test.c
@@ -193,6 +193,10 @@ TEST(create_ruleset_checks_ordering)
 	ASSERT_EQ(-1, landlock_create_ruleset(&ruleset_attr, -1, 0));
 	ASSERT_EQ(E2BIG, errno);
 
+	/* Checks invalid ruleset_attr pointer. */
+	ASSERT_EQ(-1, landlock_create_ruleset(NULL, sizeof(ruleset_attr), 0));
+	ASSERT_EQ(EFAULT, errno);
+
 	/* Checks too small ruleset_attr size. */
 	ASSERT_EQ(-1, landlock_create_ruleset(&ruleset_attr, 0, 0));
 	ASSERT_EQ(EINVAL, errno);
@@ -229,6 +233,15 @@ TEST(add_rule_checks_ordering)
 	ASSERT_EQ(-1, landlock_add_rule(-1, 0, NULL, 0));
 	ASSERT_EQ(EBADF, errno);
 
+	/* Checks non-ruleset FD. */
+	path_beneath_attr.parent_fd =
+		open("/dev/null", O_RDONLY | O_CLOEXEC);
+	ASSERT_LE(0, path_beneath_attr.parent_fd);
+	ASSERT_EQ(-1, landlock_add_rule(path_beneath_attr.parent_fd, 0, NULL, 0));
+	ASSERT_EQ(EBADFD, errno);
+	ASSERT_EQ(0, close(path_beneath_attr.parent_fd));
+	path_beneath_attr.parent_fd = -1;
+
 	/* Checks invalid rule type. */
 	ASSERT_EQ(-1, landlock_add_rule(ruleset_fd, 0, NULL, 0));
 	ASSERT_EQ(EINVAL, errno);

---
base-commit: 7fb701e686ca2395cb196a473617499557d0e56c
change-id: 20270102-selftests-landlock-base-6a6ecd2b0823

Abra cadabra,
-- 
Joseph Morse <still_@mailum.com>

