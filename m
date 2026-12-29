From: Ardit Dulemata <a.dulemata@endian.com>
Date: Tue, 29 Dec 2026 16:57:42 +0100
Subject: [PATCH v2] io_uring/sqpoll: fix unused SQPOLL thread spinning on
 32-bit
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-sqpoll-32bit-spin-v2-1-23cecf4eb849@endian.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/32NQQ6CMBBFr0JmbQ0dKUFX3MOwgHaQMdhiB4mGc
 HcB9y5f8v77MwhFJoFLMkOkiYWDXwEPCdiu9jdS7FYGTDHXiGclzyH0vTphw6OSgb3SWteErs2
 dMbDuhkgtv/fmtfqxvJo72XELbUbHMob42U8nvXn/+pNWWjVFZtPCoDVtVpJ3XPujDQ+olmX5A
 h8rtUfFAAAA
X-Change-ID: 20261229-sqpoll-32bit-spin-111ae2df6d55
To: Jens Axboe <axboe@kernel.dk>
Cc: Pavel Begunkov <asml.silence@gmail.com>, io-uring@vger.kernel.org, 
 regressions@lists.linux.dev, stable@vger.kernel.org, 
 Ardit Dulemata <a.dulemata@endian.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798559870; l=1028;
 i=a.dulemata@endian.com; s=20261229; h=from:subject:message-id;
 bh=eZZ9xeFpZuolrqgqnqIfDY7JCI5mZ+8DNFPfVB+pvlo=;
 b=6NRdgVdRYMSbw3swKV1LFO4BY1whXoTS+dchb+SuuEj9U4hOSACP9pmT2/0cLJwKBs84C8Wq1
 IgvAdOrfNT1ARqHhYRzB7KN/x7tGPLietQV8EVg9zWuc+F+MFAlNRIf
X-Developer-Key: i=a.dulemata@endian.com; a=ed25519;
 pk=4iHuIIZA5p/nOXAozNIc6mjZwVRwjMCLWIXMfo8oS+Y=
X-Endpoint-Received: by B4 Relay for a.dulemata@endian.com/20261229 with auth_id=2036
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

io_sq_thread() starts with timeout = 0 and only sleeps once jiffies is
past it. On 32-bit, jiffies starts 300 seconds before it wraps to 0, so
an unused SQPOLL thread spins until then. Start with jiffies - 1 instead.

Fixes: 7d41e8543d80 ("io_uring: remove indirect ctx into sqo injection")
Cc: stable@vger.kernel.org
Signed-off-by: Ardit Dulemata <a.dulemata@endian.com>
---
 io_uring/sqpoll.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/io_uring/sqpoll.c b/io_uring/sqpoll.c
index 4e31474121..e783576ffe 100644
--- a/io_uring/sqpoll.c
+++ b/io_uring/sqpoll.c
@@ -304,7 +304,7 @@ static int io_sq_thread(void *data)
 {
 	struct io_sq_data *sqd = data;
 	struct io_ring_ctx *ctx;
-	unsigned long timeout = 0;
+	unsigned long timeout = jiffies - 1;
 	char buf[TASK_COMM_LEN] = {};
 	DEFINE_WAIT(wait);
 

---
base-commit: ec4bfec84a86f7dc056c3d44d7bf27e394e2c2d7
change-id: 20261229-sqpoll-32bit-spin-111ae2df6d55

Best regards,
--  
Ardit Dulemata <a.dulemata@endian.com>

