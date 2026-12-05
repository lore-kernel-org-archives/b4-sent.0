From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 06 Dec 2026 01:05:12 +0800
Subject: [PATCH 3/4] media: cx18: keep the pack header check inside the
 buffer
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261206-cx18-ivtv-bounds-v1-3-8d451af5ec19@gmail.com>
References: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
In-Reply-To: <20261206-cx18-ivtv-bounds-v1-0-8d451af5ec19@gmail.com>
To: Andy Walls <awalls@md.metrocast.net>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>
Cc: linux-media@vger.kernel.org, Maoyi Xie <maoyixie.tju@gmail.com>, 
 Hans Verkuil <hverkuil@kernel.org>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796490309; l=1383;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=zBKnC96h3YfkOlvLHjp2HJmt3JQm7oLBElIJ2IW3G/w=;
 b=0t8TclC7gQPoicgrdOy0hJo4YynsgSGL+Set6P+tO6yfIau3f8JiaxDdltmHXBZ4YffcFBsas
 jVdMzmG34W+A+4GXUERphYh2BDjdFJ+AmSwu1TR+5e/dkwjTtN9wX6e
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

cx18_copy_buf_to_user() tests for a pack header only if at least 16
bytes are left. The test reads up to q[16 + stuffing]. With a full
buffer, that is up to 8 bytes past the end of the allocation.

Skip a pack header that does not fit in the buffer.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 1c1e45d17b66 ("V4L/DVB (7786): cx18: new driver for the Conexant CX23418 MPEG encoder chip")
Cc: stable@vger.kernel.org
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/pci/cx18/cx18-fileops.c | 4 ++++
 1 file changed, 4 insertions(+)

diff --git a/drivers/media/pci/cx18/cx18-fileops.c b/drivers/media/pci/cx18/cx18-fileops.c
index 445afcd3092b..0236934cfce9 100644
--- a/drivers/media/pci/cx18/cx18-fileops.c
+++ b/drivers/media/pci/cx18/cx18-fileops.c
@@ -329,6 +329,10 @@ static size_t cx18_copy_buf_to_user(struct cx18_stream *s,
 
 			/* Get the count of stuffing bytes & verify them */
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

