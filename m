From: Joonho Lee <mynameisjune111@gmail.com>
Date: Mon, 21 Dec 2026 10:13:28 +0900
Subject: [PATCH v36 07/16] virtio_ring: allow bidirectional DMA for
 writable buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261221-fix-virtio-snd-recovery-final-v36-7-7d78a4654466@gmail.com>
References: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
In-Reply-To: <20261221-fix-virtio-snd-recovery-final-v36-0-7d78a4654466@gmail.com>
To: Takashi Iwai <tiwai@suse.com>
Cc: corbet@lwn.net, skhan@linuxfoundation.org, rdunlap@infradead.org, 
 perex@perex.cz, mst@redhat.com, jasowangio@gmail.com, eperezma@redhat.com, 
 xuanzhuo@linux.alibaba.com, anton.yakovlev@opensynergy.com, 
 linux-doc@vger.kernel.org, linux-sound@vger.kernel.org, 
 virtualization@lists.linux.dev, Joonho Lee <mynameisjune111@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797815610; l=5202;
 i=mynameisjune111@gmail.com; s=default; h=from:subject:message-id;
 bh=diJvZqdbxv9Bk9AF/7hwSKWTl+VMEJdm/GgZm4GXZKU=;
 b=m07nQKpfG1EqKWBUY4lChwh8O7H8Tb15IUHMh2shPfzmBXEZux99S1jmVh7XRTd9wzPv8W0Uw
 N2QI7gGPUrADAXFiS75a01hZfJi4pPnsveIPuMSeFPb6/RSsmRgRo8K
X-Developer-Key: i=mynameisjune111@gmail.com; a=ed25519;
 pk=wqkZdvfcC8g8fDi6f0Y58LlaXIo+ubf6Y/9Lr9yhshc=
X-Endpoint-Received: by B4 Relay for mynameisjune111@gmail.com/default with auth_id=1508
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A driver may initialize a response buffer before handing it to the
device. DMA_FROM_DEVICE mappings need not preserve those writes. Let
the driver select bidirectional mapping on an unused queue and use the
same direction for unmap on both ring formats. Keep descriptor
permissions and caller-owned premapped mappings unchanged.

OpenAI Codex assisted with the implementation and commit message.

Signed-off-by: Joonho Lee <mynameisjune111@gmail.com>
---
 drivers/virtio/virtio_ring.c | 34 ++++++++++++++++++++++++++++------
 include/linux/virtio.h       |  2 ++
 2 files changed, 30 insertions(+), 6 deletions(-)

diff --git a/drivers/virtio/virtio_ring.c b/drivers/virtio/virtio_ring.c
index ab7f38fd05b0a5d3224caabb56f8977c34f383c3..dec07d732dbbc39add2467b81edb840a4022183f 100644
--- a/drivers/virtio/virtio_ring.c
+++ b/drivers/virtio/virtio_ring.c
@@ -194,6 +194,7 @@ struct vring_virtqueue {
 
 	/* Is DMA API used? */
 	bool use_map_api;
+	bool inbuf_bidirectional;
 
 	/* Can we use weak barriers? */
 	bool weak_barriers;
@@ -330,6 +331,25 @@ static void vring_free(struct virtqueue *_vq);
 
 #define to_vvq(_vq) container_of_const(_vq, struct vring_virtqueue, vq)
 
+static enum dma_data_direction vring_inbuf_dir(const struct vring_virtqueue *vq)
+{
+	return vq->inbuf_bidirectional ? DMA_BIDIRECTIONAL : DMA_FROM_DEVICE;
+}
+
+/**
+ * virtqueue_set_inbuf_bidirectional - preserve CPU writes to device-writable buffers
+ * @vq: newly created queue, before publishing any descriptors
+ *
+ * Use the same direction on map and unmap. Descriptor permissions do not
+ * change. Callers using premapped buffers still own their DMA mappings.
+ */
+void virtqueue_set_inbuf_bidirectional(struct virtqueue *vq)
+{
+	if (WARN_ON_ONCE(vq->num_free != virtqueue_get_vring_size(vq)))
+		return;
+	to_vvq(vq)->inbuf_bidirectional = to_vvq(vq)->use_map_api;
+}
+EXPORT_SYMBOL_GPL(virtqueue_set_inbuf_bidirectional);
 
 static inline bool virtqueue_is_packed(const struct vring_virtqueue *vq)
 {
@@ -588,7 +608,7 @@ static unsigned int vring_unmap_one_split(const struct vring_virtqueue *vq,
 				   extra->addr,
 				   extra->len,
 				   (flags & VRING_DESC_F_WRITE) ?
-				   DMA_FROM_DEVICE : DMA_TO_DEVICE,
+				   vring_inbuf_dir(vq) : DMA_TO_DEVICE,
 				   0);
 
 out:
@@ -751,7 +771,7 @@ static inline int virtqueue_add_split(struct vring_virtqueue *vq,
 			if (++sg_count != total_sg)
 				flags |= VRING_DESC_F_NEXT;
 
-			if (vring_map_one_sg(vq, sg, DMA_FROM_DEVICE, &addr, &len,
+			if (vring_map_one_sg(vq, sg, vring_inbuf_dir(vq), &addr, &len,
 					     premapped, attr))
 				goto unmap_release;
 
@@ -1374,6 +1394,7 @@ static struct virtqueue *__vring_new_virtqueue_split(unsigned int index,
 #endif
 	vq->map = map;
 	vq->use_map_api = vring_use_map_api(vdev);
+	vq->inbuf_bidirectional = false;
 
 	vq->indirect = virtio_has_feature(vdev, VIRTIO_RING_F_INDIRECT_DESC) &&
 		!context;
@@ -1498,7 +1519,7 @@ static void vring_unmap_extra_packed(const struct vring_virtqueue *vq,
 	virtqueue_unmap_page_attrs(&vq->vq,
 				   extra->addr, extra->len,
 				   (flags & VRING_DESC_F_WRITE) ?
-				   DMA_FROM_DEVICE : DMA_TO_DEVICE,
+				   vring_inbuf_dir(vq) : DMA_TO_DEVICE,
 				   0);
 }
 
@@ -1567,7 +1588,7 @@ static int virtqueue_add_indirect_packed(struct vring_virtqueue *vq,
 	for (n = 0; n < out_sgs + in_sgs; n++) {
 		for (sg = sgs[n]; sg; sg = sg_next(sg)) {
 			if (vring_map_one_sg(vq, sg, n < out_sgs ?
-					     DMA_TO_DEVICE : DMA_FROM_DEVICE,
+					     DMA_TO_DEVICE : vring_inbuf_dir(vq),
 					     &addr, &len, premapped, attr))
 				goto unmap_release;
 
@@ -1736,7 +1757,7 @@ static inline int virtqueue_add_packed(struct vring_virtqueue *vq,
 			dma_addr_t addr;
 
 			if (vring_map_one_sg(vq, sg, n < out_sgs ?
-					     DMA_TO_DEVICE : DMA_FROM_DEVICE,
+					     DMA_TO_DEVICE : vring_inbuf_dir(vq),
 					     &addr, &len, premapped, attr))
 				goto unmap_release;
 
@@ -1912,7 +1933,7 @@ static inline int virtqueue_add_packed_in_order(struct vring_virtqueue *vq,
 				flags |= cpu_to_le16(VRING_DESC_F_WRITE);
 
 			if (vring_map_one_sg(vq, sg, n < out_sgs ?
-					     DMA_TO_DEVICE : DMA_FROM_DEVICE,
+					     DMA_TO_DEVICE : vring_inbuf_dir(vq),
 					     &addr, &len, premapped, attr))
 				goto unmap_release;
 
@@ -2629,6 +2650,7 @@ static struct virtqueue *__vring_new_virtqueue_packed(unsigned int index,
 #endif
 	vq->map = map;
 	vq->use_map_api = vring_use_map_api(vdev);
+	vq->inbuf_bidirectional = false;
 
 	vq->indirect = virtio_has_feature(vdev, VIRTIO_RING_F_INDIRECT_DESC) &&
 		!context;
diff --git a/include/linux/virtio.h b/include/linux/virtio.h
index f923e42cfd01104a59d4cbca3c8d17a23fd1747f..02214ea7902a1adf5cd8cd39bf9b955143347466 100644
--- a/include/linux/virtio.h
+++ b/include/linux/virtio.h
@@ -91,6 +91,8 @@ int virtqueue_add_sgs(struct virtqueue *vq,
 		      void *data,
 		      gfp_t gfp);
 
+void virtqueue_set_inbuf_bidirectional(struct virtqueue *vq);
+
 struct device *virtqueue_dma_dev(struct virtqueue *vq);
 
 bool virtqueue_kick(struct virtqueue *vq);

-- 
Git-157)

