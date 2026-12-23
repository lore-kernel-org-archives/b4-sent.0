From: Daejun Park <daejun7.park@samsung.com>
Date: Wed, 23 Dec 2026 16:06:45 +0900
Subject: [PATCH] f2fs: fix the maximum iostat period
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-f2fs-iostat-period-v1-1-6da0da21fc90@samsung.com>
X-B4-Tracking: v=1; b=H4sIAARzK2sC/x3MMQqAMAxA0atIZgNt1CJeRRykJprFSiMiiHe3O
 P7h/QeMs7LBUD2Q+VLTtJfwdQVxm/eVUZfSQI6CJ2pQSAw12TmfeBSbFvS9tE4ih66LUOCRWfT
 +p+P0vh+Rl/dcZAAAAA==
To: Jaegeuk Kim <jaegeuk@kernel.org>, Chao Yu <chao@kernel.org>
Cc: linux-f2fs-devel@lists.sourceforge.net, linux-kernel@vger.kernel.org, 
 pdaejun@gmail.com, Daejun Park <daejun7.park@samsung.com>
X-Mailer: b4 0.13.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798009604; l=1205;
 i=daejun7.park@samsung.com; s=20261006; h=from:subject:message-id;
 bh=HRNc/gu0QZiAO69yxxtjusACQDUNIk9UTi2o6rBfc50=;
 b=DN3C++3saJwRloYwM4BlJdOdkT9LOh0+1M2fjr6z+o+WX585ukBuQJx3vbDziDhk29yJUo/yd
 oK5GR8f2JQSCkiAVyJlDGrlEonbuhzGnCvkHy9ODzLYyz0OVzz+wQWF
X-Developer-Key: i=daejun7.park@samsung.com; a=ed25519;
 pk=4yUfDqGRZTIj0Ik43z1GoMZRWCNm/rgX6uJuM9dtNIg=
X-Endpoint-Received: by B4 Relay for daejun7.park@samsung.com/20261006 with auth_id=1122
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The comment above MAX_IOSTAT_PERIOD_MS says that the maximum is 1 day,
but the value is 8640000 ms, which is 2.4 hours. Writing a longer period
to iostat_period_ms fails with -EINVAL.

Add the missing zero.

Fixes: 2bc4bea33848 ("f2fs: add tracepoint for f2fs iostat")
Signed-off-by: Daejun Park <daejun7.park@samsung.com>
---
Tested in a QEMU guest. Writing 86400000 to iostat_period_ms failed before
and works now. 86400001 is still rejected.
---
 fs/f2fs/iostat.h | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/fs/f2fs/iostat.h b/fs/f2fs/iostat.h
index 2025225b5..55c268b5b 100644
--- a/fs/f2fs/iostat.h
+++ b/fs/f2fs/iostat.h
@@ -21,7 +21,7 @@ enum iostat_lat_type {
 #define DEFAULT_IOSTAT_PERIOD_MS	3000
 #define MIN_IOSTAT_PERIOD_MS		100
 /* maximum period of iostat tracing is 1 day */
-#define MAX_IOSTAT_PERIOD_MS		8640000
+#define MAX_IOSTAT_PERIOD_MS		86400000
 
 struct iostat_lat_info {
 	unsigned long sum_lat[MAX_IO_TYPE][NR_PAGE_TYPE];	/* sum of io latencies */

---
base-commit: 7b9e3243d8c3b553e14c283d111f274308f8975a
change-id: 20261223-f2fs-iostat-period-18f40fce655c

Best regards,
-- 
Daejun Park <daejun7.park@samsung.com>

