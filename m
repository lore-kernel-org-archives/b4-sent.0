From: Pavee Zheng <pavee.zheng@gmail.com>
Date: Thu, 17 Dec 2026 22:28:36 +0800
Subject: [PATCH] dm vdo: fix blkg refcount leak in read_block()
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261217-patch-fix-dm-vdo-read-block-blkg-leak-v1-1-738168453281@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yWNQQ6CQAxFr0K6tgkzEY1exbgY2gp1kCEzQEwId
 7fq5idv8d/boEhWKXCtNsiyatE0GrhDBdSHsRNUNgZf+5Pz7oxTmKnHh76RX7hywiyBsR0SRdv
 Y4SAhYhDy1PDl6JoazDVlscuvc7v/uSztU2j+ymHfPwRg3Z2JAAAA
X-Change-ID: 20261217-patch-fix-dm-vdo-read-block-blkg-leak-aec2c5d94150
To: Matthew Sakai <msakai@redhat.com>, Alasdair Kergon <agk@redhat.com>, 
 Mike Snitzer <snitzer@kernel.org>, Mikulas Patocka <mpatocka@redhat.com>, 
 Benjamin Marzinski <bmarzins@redhat.com>
Cc: dm-devel@lists.linux.dev, linux-kernel@vger.kernel.org, 
 Pavee Zheng <pavee.zheng@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797517725; l=2735;
 i=pavee.zheng@gmail.com; s=20261203; h=from:subject:message-id;
 bh=+7RCtEL/SM+yYL+SdQcYhGN5jmR1ZBlIEZLcFJvNtBY=;
 b=BtIRsLXF1I8txS84ZazvJLVZwT+XcICsQQEozuHkRuKBfV/0X5fyja+sQFhuAIS/gwP7Ut08y
 CNK669Ux9jvAEF7kanHN0ARfOYxL3Z2YTqWEheb0xo7rg1sGcuxSZeO
X-Developer-Key: i=pavee.zheng@gmail.com; a=ed25519;
 pk=tKWX/JHvHgKJscWsVefc3+t39eSysVDI8/ZkQl1Rlyo=
X-Endpoint-Received: by B4 Relay for pavee.zheng@gmail.com/20261203 with auth_id=1729
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Pooled data_vio objects preserve vio->bio->bi_bdev across reuse:
send_bio_to_device() sets bi_bdev to the backing device via
bio_set_dev(), bio_endio() clears bi_blkg without clearing bi_bdev, and
launch_bio() only zeroes fields before vio.

When a reused data_vio services a full-block uncompressed read in
read_block(), bio_reset(vio->bio, vio->bio->bi_bdev, opf) sees the
non-NULL bi_bdev and takes a blkcg_gq reference via bio_associate_blkg()
under CONFIG_BLK_CGROUP. The following bio_init_clone() call invokes
bio_init(), which overwrites bio->bi_blkg with NULL without calling
blkg_put(), leaking a blkcg_gq reference on every reused full-block
uncompressed read. Because blkg->refcnt never drops to zero,
blkg_free_workfn() cannot run, pinning the blkcg_gq, its blkcg css, and
the backing request_queue.

Replace bio_reset() with bio_uninit() before bio_init_clone() so any
prior bio state is released without taking a blkcg_gq reference that
bio_init() would overwrite. Freshly allocated bios from vdo_create_bio()
are zero-initialized, and subsequent non-clone reuse via vio_reset_bio()
restores bi_io_vec and bi_max_vecs.

Fixes: 79535a7881c0 ("dm vdo: add data_vio, the request object which services incoming bios")
Cc: stable@vger.kernel.org
Signed-off-by: Pavee Zheng <pavee.zheng@gmail.com>
---
Note on tooling and verification:
This bug was identified and the patch and commit message were drafted
with assistance from an AI coding assistant, then verified by source
inspection against the block layer and dm-vdo code.

Compile-tested on arm64 (Debian GCC 12.2.0) using defconfig with
CONFIG_MD=y, CONFIG_BLK_DEV_DM=y, CONFIG_DM_VDO=m, and
CONFIG_BLK_CGROUP=y; make W=1 drivers/md/dm-vdo/data-vio.o succeeded
with 0 errors and 0 warnings. A full kernel/module link and dm-vdo
runtime testing were not performed.
---
 drivers/md/dm-vdo/data-vio.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/drivers/md/dm-vdo/data-vio.c b/drivers/md/dm-vdo/data-vio.c
index 370d4239ba31..122d7ec1a34e 100644
--- a/drivers/md/dm-vdo/data-vio.c
+++ b/drivers/md/dm-vdo/data-vio.c
@@ -1565,7 +1565,7 @@ static void read_block(struct vdo_completion *completion)
 					       data_vio->mapped.pbn);
 		} else {
 			/* A full 4k read. Use the incoming bio to avoid having to copy the data */
-			bio_reset(vio->bio, vio->bio->bi_bdev, opf);
+			bio_uninit(vio->bio);
 			bio_init_clone(data_vio->user_bio->bi_bdev, vio->bio,
 				       data_vio->user_bio, GFP_KERNEL);
 

---
base-commit: ddbc383fddf8bd27e9e49401ce775f5ec80b8fbe
change-id: 20261217-patch-fix-dm-vdo-read-block-blkg-leak-aec2c5d94150

Best regards,
--  
Pavee Zheng <pavee.zheng@gmail.com>

