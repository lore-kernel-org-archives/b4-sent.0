From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Tue, 15 Dec 2026 13:10:32 +0800
Subject: [PATCH] memstick: ms_block: check pages_in_block against the cache
 bitmap size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261215-ms-block-pages-in-block-v1-1-44e23ee574ee@gmail.com>
X-B4-Tracking: v=1; b=H4sIAMfLIGsC/3WMSw7CMAwFr1J5jaUmUgviKoiF47qt+aRVXBBS1
 buTAFuW8zRvVjBJKgbHaoUkTzWdYga3q4BHioOgdpnB17513jV4Nwy3ia840yCGGn9YH9p+z9m
 groH8npP0+vqUT+cv2yNchJeSK0YgEwyJIo9l+hcuGmzbGzRtUymqAAAA
X-Change-ID: 20261215-ms-block-pages-in-block-086f7c215ad5
To: Maxim Levitsky <maximlevitsky@gmail.com>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, Alex Dubov <oakad@yahoo.com>, 
 Ulf Hansson <ulfh@kernel.org>, linux-mmc@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797311431; l=1657;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=KrserLVVq1ZeINVzYhuoxXhxecjexMC0g9Jav1RLoR0=;
 b=zHfxt6658LxMkKQg/32u6Ygz1YFIQafB9B9K5OO6GtettFGm/6tuDIsYMjcS30SUBu6m8heWK
 lUKt97J/LRUCclM/qFTTdXdzGLFIZujLXfgPTq9U1W0W5X0aiSJjBgJ
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The write cache keeps one bit per page in valid_cache_bitmap, a single
unsigned long. pages_in_block comes from the card boot page, and
msb_init_card() does not check it against BITS_PER_LONG. For a card with
more pages per block, bitmap_zero() in msb_cache_discard() writes past
the field at probe time.

Reject such a card. Real cards have 16 or 32 pages per block.

Noticed during an LLM-assisted review of msb_init_card(). Reproduced in
a userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: 0ab30494bc4f ("memstick: add support for legacy memorysticks")
Cc: stable@vger.kernel.org
Co-developed-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Kaixuan Li <kaixuan.li@ntu.edu.sg>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/memstick/core/ms_block.c | 5 +++++
 1 file changed, 5 insertions(+)

diff --git a/drivers/memstick/core/ms_block.c b/drivers/memstick/core/ms_block.c
index 5cc57a3eb870..334cc9e5577b 100644
--- a/drivers/memstick/core/ms_block.c
+++ b/drivers/memstick/core/ms_block.c
@@ -1748,6 +1748,11 @@ static int msb_init_card(struct memstick_dev *card)
 		return -EINVAL;
 	}
 
+	if (msb->pages_in_block > BITS_PER_LONG) {
+		pr_err("Too many pages per block: %d\n", msb->pages_in_block);
+		return -EINVAL;
+	}
+
 	msb->block_buffer = kzalloc(msb->block_size, GFP_KERNEL);
 	if (!msb->block_buffer)
 		return -ENOMEM;

---
base-commit: 2923819d61f8c81e924bf3ed73a5a136a5df5e22
change-id: 20261215-ms-block-pages-in-block-086f7c215ad5

Best regards,
-- 
Maoyi Xie <maoyixie.tju@gmail.com>

