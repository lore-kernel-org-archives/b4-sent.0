From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 21:26:34 +0000
Subject: [PATCH 6.1.y] udmabuf: change folios array from kmalloc to
 kvmalloc
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 8bit
Message-Id: <20261211-udmabuf-61-v1-1-b48743a6657b@certik.com>
X-B4-Tracking: v=1; b=H4sIAIlqHGsC/0WNwQ7CIBBEf6XZs1tdNGj8FeNhga3FKBgoRtP03
 wU9eJyXmTczZEleMhy7GZI8ffYx1ECrDuzI4SLoXc2gNkqTIsLi7mzKgJqQt3vesTDJgaAOHkk
 G//rKTqB76t9w/uFczFXs1EStaDgLmsTBjg1lCW6K8YaNr/8HsCwfAMPwnKAAAAA=
X-Change-ID: 20261211-udmabuf-61-a37a4aea1e81
To: stable@vger.kernel.org
Cc: Huan Yang <link@vivo.com>, Vivek Kasireddy <vivek.kasireddy@intel.com>, 
 Christian Koenig <christian.koenig@amd.com>, 
 Gerd Hoffmann <kraxel@redhat.com>, dri-devel@lists.freedesktop.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797024393; l=3703;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=pLRme2JeJ0vKOZlP/Mjrl+XJTPe+vFvgyZuylhERxcg=;
 b=1UQaqnWoHzw7LiSeZiftqLbX0k6ZfIE47tNYkUGuD5JmnpfvxYS4dsj5r8pNUEyZfx41GGBrI
 7Rmb/abbQ6jDFEO3J+dybVaLUQGu4yQ/uvAM4erWL9AYuKnQk5RYDqq
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Huan Yang <link@vivo.com>

commit 1c0844c6184e658064e14c4335885785ad3bf84b upstream.

When PAGE_SIZE 4096, MAX_PAGE_ORDER 10, 64bit machine,
page_alloc only support 4MB.
If above this, trigger this warn and return NULL.

udmabuf can change size limit, if change it to 3072(3GB), and then alloc
3GB udmabuf, will fail create.

[ 4080.876581] ------------[ cut here ]------------
[ 4080.876843] WARNING: CPU: 3 PID: 2015 at mm/page_alloc.c:4556 __alloc_pages+0x2c8/0x350
[ 4080.878839] RIP: 0010:__alloc_pages+0x2c8/0x350
[ 4080.879470] Call Trace:
[ 4080.879473]  <TASK>
[ 4080.879473]  ? __alloc_pages+0x2c8/0x350
[ 4080.879475]  ? __warn.cold+0x8e/0xe8
[ 4080.880647]  ? __alloc_pages+0x2c8/0x350
[ 4080.880909]  ? report_bug+0xff/0x140
[ 4080.881175]  ? handle_bug+0x3c/0x80
[ 4080.881556]  ? exc_invalid_op+0x17/0x70
[ 4080.881559]  ? asm_exc_invalid_op+0x1a/0x20
[ 4080.882077]  ? udmabuf_create+0x131/0x400

Because MAX_PAGE_ORDER, kmalloc can max alloc 4096 * (1 << 10), 4MB
memory, each array entry is pointer(8byte), so can save 524288 pages(2GB).

Further more, costly order(order 3) may not be guaranteed that it can be
applied for, due to fragmentation.

This patch change udmabuf array use kvmalloc_array, this can fallback
alloc into vmalloc, which can guarantee allocation for any size and does
not affect the performance of kmalloc allocations.

Signed-off-by: Huan Yang <link@vivo.com>
Acked-by: Christian König <christian.koenig@amd.com>
Acked-by: Vivek Kasireddy <vivek.kasireddy@intel.com>
Signed-off-by: Vivek Kasireddy <vivek.kasireddy@intel.com>
Link: https://patchwork.freedesktop.org/patch/msgid/20240918025238.2957823-3-link@vivo.com
[ adapted to 6.1.y: use the page array as in the 6.6.y backport ]
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
6.1.y still uses the struct page array, so only the pages allocation
and its two kfree() calls change, as in the 6.6.y backport (same
patch-id). The offsets and vmap hunks have no counterpart here.

Tested on v6.1.194: x86_64 allmodconfig W=1 build of
drivers/dma-buf/udmabuf.o, base vs patched, no new warnings. Both
kernels boot under QEMU/KVM and pass the udmabuf selftest, plus a
64 MiB memfd export and an invalid-memfd error path. The high-order
allocation failure itself was not reproduced.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 drivers/dma-buf/udmabuf.c | 8 ++++----
 1 file changed, 4 insertions(+), 4 deletions(-)

diff --git a/drivers/dma-buf/udmabuf.c b/drivers/dma-buf/udmabuf.c
index 3ba357451074..1342037420f1 100644
--- a/drivers/dma-buf/udmabuf.c
+++ b/drivers/dma-buf/udmabuf.c
@@ -118,7 +118,7 @@ static void release_udmabuf(struct dma_buf *buf)
 
 	for (pg = 0; pg < ubuf->pagecount; pg++)
 		put_page(ubuf->pages[pg]);
-	kfree(ubuf->pages);
+	kvfree(ubuf->pages);
 	kfree(ubuf);
 }
 
@@ -205,8 +205,8 @@ static long udmabuf_create(struct miscdevice *device,
 	if (!ubuf->pagecount)
 		goto err;
 
-	ubuf->pages = kmalloc_array(ubuf->pagecount, sizeof(*ubuf->pages),
-				    GFP_KERNEL);
+	ubuf->pages = kvmalloc_array(ubuf->pagecount, sizeof(*ubuf->pages),
+				     GFP_KERNEL);
 	if (!ubuf->pages) {
 		ret = -ENOMEM;
 		goto err;
@@ -305,7 +305,7 @@ static long udmabuf_create(struct miscdevice *device,
 		put_page(ubuf->pages[--pgbuf]);
 	if (memfd)
 		fput(memfd);
-	kfree(ubuf->pages);
+	kvfree(ubuf->pages);
 	kfree(ubuf);
 	return ret;
 }

---
base-commit: 4560fa720c48d7341a248bbd0d722db71ba6b421
change-id: 20261211-udmabuf-61-a37a4aea1e81

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

