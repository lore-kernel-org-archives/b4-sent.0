From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 15:29:20 +0000
Subject: [PATCH] media: v4l2-jpeg: do not rewind the stream after Huffman
 tables
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-v4l2-jpeg-dht-rewind-v1-1-edf8b91a5c0f@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMSwqDMBRG4a3IHXshCcU+tiIO8virV0oqidqCu
 PdGO/wG52yUkQSZHtVGCatkeccCXVfkBxt7sIRiMso02ijN6+VleJzQcxhmTvhIDHx12t2UCnf
 rQSWdEp7yPbdt93de3Ag/Hy/a9x8QEyTyeAAAAA==
X-Change-ID: 20261201-v4l2-jpeg-dht-rewind-7b1b800d9ace
To: Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Hans Verkuil <hverkuil@kernel.org>
Cc: Philipp Zabel <p.zabel@pengutronix.de>, linux-media@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138959; l=1344;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=aWLp6MqVSailSi0Kcnlrbz0W463h6eMohJFSQQc9yxM=;
 b=jaZty08v8i9xNLmpau+SDOaO/CIFQD/DGTtLAglBn80Y1amrzagIZJ/qTkkVJUXnEjwFwWba8
 Gz7ZrKejLqMAqIDIdOUIV5z6+BlBibZEN+1RUUABYEql+RIYQcgmlri
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

After the table loop len is normally 0, so jpeg_skip(stream, len - 2)
moves the stream back two bytes and the next marker search rescans the
end of the last table. Return 0, as the quantization table parser does.

Fixes: 50733b5b9102 ("media: add v4l2 JPEG helpers")
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
Host test, parser built in userspace: a DHT ending in FF C4 gives -EINVAL
before and 0 after; a normal header parses the same.
arm64 allmodconfig W=1 build is clean. Not run on coda hardware.

Developed with Claude (Anthropic) as a coding assistant, which wrote the
code and this message. I reviewed it.
---
 drivers/media/v4l2-core/v4l2-jpeg.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/media/v4l2-core/v4l2-jpeg.c b/drivers/media/v4l2-core/v4l2-jpeg.c
index 36a0f1a1b0d9..8b80f4b5311b 100644
--- a/drivers/media/v4l2-core/v4l2-jpeg.c
+++ b/drivers/media/v4l2-core/v4l2-jpeg.c
@@ -525,7 +525,7 @@ static int jpeg_parse_huffman_tables(struct jpeg_stream *stream,
 		}
 	}
 
-	return jpeg_skip(stream, len - 2);
+	return 0;
 }
 
 /* B.2.4.4 Restart interval definition syntax */

---
base-commit: 95c189b26efb07257888ccf9d873a5c366aafbc6
change-id: 20261201-v4l2-jpeg-dht-rewind-7b1b800d9ace

Best regards,
--  
Arun Iyengar <aiyengar1990@gmail.com>

