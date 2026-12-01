From: Arun Iyengar <aiyengar1990@gmail.com>
Date: Tue, 01 Dec 2026 15:26:59 +0000
Subject: [PATCH 3/5] media: staging: cedrus: h265: reject a slice data
 offset past the slice
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-b4-cedrus-bitreader-v1-3-678ded51faf1@gmail.com>
References: <20261201-b4-cedrus-bitreader-v1-0-678ded51faf1@gmail.com>
In-Reply-To: <20261201-b4-cedrus-bitreader-v1-0-678ded51faf1@gmail.com>
To: Maxime Ripard <mripard@kernel.org>, 
 Paul Kocialkowski <paulk@sys-base.io>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Greg Kroah-Hartman <gregkh@linuxfoundation.org>, 
 Chen-Yu Tsai <wens@kernel.org>, Jernej Skrabec <jernej.skrabec@gmail.com>, 
 Samuel Holland <samuel@sholland.org>, Hans Verkuil <hverkuil@kernel.org>
Cc: linux-media@vger.kernel.org, linux-staging@lists.linux.dev, 
 linux-arm-kernel@lists.infradead.org, linux-sunxi@lists.linux.dev, 
 linux-kernel@vger.kernel.org, Emmanuel Gil Peyrot <linkmauve@linkmauve.fr>, 
 Ezequiel Garcia <ezequiel@vanguardiasur.com.ar>, 
 Dmitry Osipenko <dmitry.osipenko@collabora.com>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, stable@vger.kernel.org, 
 Arun Iyengar <aiyengar1990@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796138816; l=1085;
 i=aiyengar1990@gmail.com; s=20261110; h=from:subject:message-id;
 bh=zvYSqtBnq0K+ugx6KGZGbEkDhuPfTZERABYbYhRHtRA=;
 b=xC115KpRsQTz3EYc2ko3tRYJ6jw52KilZfQZQKaV5yJu05WljLSiZqTRLzQws8TJnnCPfqkoT
 W+E0f8iieBtC8BwQzsoXEEabqdBtwDPxAuk1SCErxnodFC9FrH0xgdJ
X-Developer-Key: i=aiyengar1990@gmail.com; a=ed25519;
 pk=zXpRgUTrhaFe6jLyPqbBy3ccfkj04w0g2690Wv3mg+0=
X-Endpoint-Received: by B4 Relay for aiyengar1990@gmail.com/20261110 with auth_id=1480
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

data_byte_offset comes from userspace and is only checked against 0; an
offset past the slice locked up the SoC. Fail the job in that case.

Fixes: 7678c5462680 ("media: cedrus: Fix decoding for some HEVC videos")
Cc: stable@vger.kernel.org
Signed-off-by: Arun Iyengar <aiyengar1990@gmail.com>
---
 drivers/staging/media/sunxi/cedrus/cedrus_h265.c | 3 +++
 1 file changed, 3 insertions(+)

diff --git a/drivers/staging/media/sunxi/cedrus/cedrus_h265.c b/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
index f10178106ba6..44539936b550 100644
--- a/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
+++ b/drivers/staging/media/sunxi/cedrus/cedrus_h265.c
@@ -457,6 +457,9 @@ static int cedrus_h265_setup(struct cedrus_ctx *ctx, struct cedrus_run *run)
 	    num_entry_point_offsets != run->h265.entry_points_count)
 		return -ERANGE;
 
+	if (slice_params->data_byte_offset > slice_bytes)
+		return -EINVAL;
+
 	log2_max_luma_coding_block_size =
 		sps->log2_min_luma_coding_block_size_minus3 + 3 +
 		sps->log2_diff_max_min_luma_coding_block_size;

-- 
2.55.0

