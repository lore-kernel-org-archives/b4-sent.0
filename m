From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:05:13 +0800
Subject: [PATCH 4/4] media: ivtv: keep the pack header check inside the
 buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-cx18-ivtv-bounds-v1-4-8d451af5ec19@gmail.com>
References: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
In-Reply-To: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
To: Andy Walls <awalls@md.metrocast.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490309; l=1348;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=p+sTzS9OLJ5gcMNU3p3JemyVoL7x+SaDpja3C27DH00=;
 b=lu0PHjCKuEx1HXTzm23SjXotuf1Vw2kU4MG487ztO3eMsqcFymYZtRnb/Wpl9EBkaUnczJNYU
 DzVHTcuQIRICT4G2RmsBRyyGZRfsuJS9VbRE9rt+osQvAf4z3R5tGak
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

ivtv_copy_buf_to_user() tests for a pack header only if at least 16
bytes are left. The test reads up to q[16 + stuffing]. That is up to 8
bytes past the data in the buffer. Those bytes then decide if a pack
header is found.

Skip a pack header that does not fit in the buffer.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness. Not tested on hardware.

Fixes: 1a0adaf37c30 ("V4L/DVB (5345): ivtv driver for Conexant cx23416/cx23415 MPEG encoder/decoder")
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/pci/ivtv/ivtv-fileops.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/media/pci/ivtv/ivtv-fileops.c b/drivers/media/pci/ivtv/ivtv-fileops.c
index e7fed9698758..20273abce9d2 100644
--- a/drivers/media/pci/ivtv/ivtv-fileops.c
+++ b/drivers/media/pci/ivtv/ivtv-fileops.c
@@ -326,6 +326,10 @@ static size_t ivtv_copy_buf_to_user(struct ivtv_stream *s, struct ivtv_buffer *b
 				continue;
 			}
 			stuffing = q[13] & 7;
+			/* The checks below read up to q[16 + stuffing] */
+			if ((char *)q + 16 + stuffing >=
+			    buf->buf + buf->bytesused)
+				continue;
 			/* all stuffing bytes must be 0xff */
 			for (i = 0; i < stuffing; i++)
 				if (q[14 + i] != 0xff)

-- 
2.34.1

