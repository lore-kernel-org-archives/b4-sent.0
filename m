From: Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
Date: Tue, 22 Dec 2026 18:39:59 +0200
Subject: [PATCH RFC] tee: qcomtee: Allow shared memory above MAX_PAGE_ORDER
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-fix-qcomtee-contig-v1-1-9714b986324d@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/6tWKk4tykwtVrJSqFYqSi3LLM7MzwNyDHUUlJIzE
 vPSU3UzU4B8JSMDIzNDIyMD3bTMCt3C5PzcktRU3eT8vJLMdF1zo1QLM2MDExPLZEMloMaColS
 gKrCh0UpBbs5KsRDB4tKkrNTkEpBxSrW1AH2mC0t7AAAA
X-Change-ID: 20261220-fix-qcomtee-contig-72e8630449c1
To: Amirreza Zarrabi <amirreza.zarrabi@oss.qualcomm.com>, 
 Jens Wiklander <jenswi@kernel.org>, Sumit Garg <sumit.garg@kernel.org>
Cc: linux-arm-msm@vger.kernel.org, op-tee@lists.trustedfirmware.org, 
 linux-kernel@vger.kernel.org, 
 Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797957600; l=5756;
 i=andreilucianbogza@gmail.com; s=20261220; h=from:subject:message-id;
 bh=zYILkX87fvV0JbiTA6kZD+Wk4DkE9JDOqJXs3D7kjwU=;
 b=RcY7XdRs+dfpwu3FERPtvna45ncQDpUb4Ky49AEVlViqouWepHMROEZLXRGbdKa4TEhhTJjD/
 An40s4Is6BYCJwbhbebpspK5Kin0s1/SDOufU/Qw6Fj7gTgmocRttvW
X-Developer-Key: i=andreilucianbogza@gmail.com; a=ed25519;
 pk=gSjsIM/k6grqTsVb+qCdydHCwYH5Q8QbPmETmkF3BvE=
X-Endpoint-Received: by B4 Relay for andreilucianbogza@gmail.com/20261220 with auth_id=1941
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

QTEE takes a memory object as one physically contiguous range, which the
driver registers as an SHM bridge. TEE_IOC_SHM_ALLOC buffers therefore
come from tee_dyn_shm_alloc_helper() and alloc_pages_exact(), which
cannot serve anything above MAX_PAGE_ORDER, 4 MiB with 4K pages.

The QSEECom compatible app loader takes the whole trusted application
image in one memory object, so an application larger than that cannot be
loaded: the allocation fails with -ENOMEM.

Take buffers above MAX_PAGE_ORDER from alloc_contig_pages(). Smaller
buffers keep the page allocator path. Without CONFIG_CONTIG_ALLOC the
large request still fails with -ENOMEM, as before.

Signed-off-by: Andrei-Lucian Bogza <andreilucianbogza@gmail.com>
---
A trusted application larger than 4 MiB cannot be loaded through the
qcomtee driver: the QSEECom compatible app loader wants the whole image
in one memory object, and TEE_IOC_SHM_ALLOC cannot allocate more than
MAX_PAGE_ORDER. The fingerprint application of the Motorola Edge 50 Pro
(SM7550) is 15 MB.

This patch takes such buffers from alloc_contig_pages(). It works on the
phone, but I am not sure it is the allocator you want, hence the RFC.
The questions I have:

1. alloc_contig_pages() can fail once memory is fragmented. For an
   application loaded at boot that has not been a problem here, but it
   is not a guarantee. Is that acceptable, or should large buffers come
   from a reserved CMA region?

2. Should this be in tee_dyn_shm_alloc_helper() instead of the qcomtee
   pool, so that other users of the helper get it too?

3. Or should user space allocate the buffer from a CMA dma-heap and pass
   it with TEE_IOC_SHM_REGISTER_FD? As far as I can see that does not
   work for qcomtee today: a memory object needs shm->paddr, which
   tee_shm_register_fd() only fills in for the TEE's own heaps.

For reference, this is what I found in the sources Motorola published
for this phone (release U2UM34.27-38-5: kernel, device tree and the
securemsm drivers). The device tree reserves two reusable CMA regions,
24 MiB and 32 MiB, and exposes them as the "qcom,qseecom" and
"qcom,qseecom-ta" dma-heaps. The qseecom driver takes the application
image as a dma-buf fd from user space. The in-kernel loader in smcinvoke
takes its buffer from the SHM bridge pool, which is 4 MiB by default.
That looks like option 3 with a reserved region, although I cannot see
which heap the closed user space actually uses.

A request above MAX_PAGE_ORDER currently also triggers the page
allocator warning; that is addressed separately in [1].

Tested on a Motorola Edge 50 Pro with v7.4-rc5 plus SM7550 support that
is not upstream yet: the 15 MB application loads through
TEE_IOC_SHM_ALLOC and the app loader, and fingerprint unlock works.
Built with W=1, with and without CONFIG_CONTIG_ALLOC.

The patch and this text were written with the help of an AI coding
assistant (Claude, from Anthropic). I reviewed and tested them.

[1] https://lore.kernel.org/r/20261026150345.284404-1-g.osokin@auroraos.dev
---
 drivers/tee/qcomtee/shm.c | 59 ++++++++++++++++++++++++++++++++++++++++++++++-
 1 file changed, 58 insertions(+), 1 deletion(-)

diff --git a/drivers/tee/qcomtee/shm.c b/drivers/tee/qcomtee/shm.c
index b67909ef3f46..e0ba6e084da6 100644
--- a/drivers/tee/qcomtee/shm.c
+++ b/drivers/tee/qcomtee/shm.c
@@ -114,15 +114,72 @@ static int qcomtee_shm_unregister(struct tee_context *ctx, struct tee_shm *shm)
 	return 0;
 }
 
+/*
+ * QTEE takes a memory object as one physically contiguous range. A buffer
+ * above MAX_PAGE_ORDER, e.g. a trusted application image passed to an app
+ * loader, cannot come from the page allocator, so take it from the
+ * contiguous memory allocator.
+ */
+#ifdef CONFIG_CONTIG_ALLOC
+static int qcomtee_shm_alloc_contig(struct tee_shm *shm, size_t size)
+{
+	unsigned long nr_pages = PFN_UP(size);
+	struct page *page;
+	int ret;
+
+	page = alloc_contig_pages(nr_pages, GFP_KERNEL | __GFP_NOWARN,
+				  numa_node_id(), NULL);
+	if (!page)
+		return -ENOMEM;
+
+	shm->kaddr = page_address(page);
+	shm->paddr = page_to_phys(page);
+	shm->size = nr_pages * PAGE_SIZE;
+	memset(shm->kaddr, 0, shm->size);
+
+	ret = qcomtee_shm_register(shm->ctx, shm, NULL, nr_pages,
+				   (unsigned long)shm->kaddr);
+	if (ret) {
+		free_contig_range(page_to_pfn(page), nr_pages);
+		shm->kaddr = NULL;
+	}
+
+	return ret;
+}
+
+static void qcomtee_shm_free_contig(struct tee_shm *shm)
+{
+	qcomtee_shm_unregister(shm->ctx, shm);
+	free_contig_range(PHYS_PFN(shm->paddr), PFN_DOWN(shm->size));
+	shm->kaddr = NULL;
+}
+#else
+static int qcomtee_shm_alloc_contig(struct tee_shm *shm, size_t size)
+{
+	return -ENOMEM;
+}
+
+static void qcomtee_shm_free_contig(struct tee_shm *shm)
+{
+}
+#endif
+
 static int pool_op_alloc(struct tee_shm_pool *pool, struct tee_shm *shm,
 			 size_t size, size_t align)
 {
+	if (get_order(size) > MAX_PAGE_ORDER)
+		return qcomtee_shm_alloc_contig(shm, size);
+
 	return tee_dyn_shm_alloc_helper(shm, size, align, qcomtee_shm_register);
 }
 
 static void pool_op_free(struct tee_shm_pool *pool, struct tee_shm *shm)
 {
-	tee_dyn_shm_free_helper(shm, qcomtee_shm_unregister);
+	/* shm->size is the request rounded up to a page: the same order. */
+	if (get_order(shm->size) > MAX_PAGE_ORDER)
+		qcomtee_shm_free_contig(shm);
+	else
+		tee_dyn_shm_free_helper(shm, qcomtee_shm_unregister);
 }
 
 static void pool_op_destroy_pool(struct tee_shm_pool *pool)

---
base-commit: fe6ff8d5d675c01793b9f051d16055dd4aa75244
change-id: 20261220-fix-qcomtee-contig-72e8630449c1

Best regards,
--  
Andrei-Lucian Bogza <andreilucianbogza@gmail.com>

