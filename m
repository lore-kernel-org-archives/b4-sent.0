From: Jerome Berclaz <jerome.berclaz@proton.me>
Date: Sat, 19 Dec 2026 14:18:10 -0800
Subject: [PATCH v3 3/5] media: tegra-vde: size the bitstream buffer from
 the frame size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-tegra-vde-fixes-v3-3-4ea951c0f2e2@proton.me>
References: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
In-Reply-To: <20261219-tegra-vde-fixes-v3-0-4ea951c0f2e2@proton.me>
To: Dmitry Osipenko <digetx@gmail.com>, 
 Marek Szyprowski <m.szyprowski@samsung.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, 
 Thierry Reding <thierry.reding@kernel.org>, 
 Jonathan Hunter <jonathanh@nvidia.com>
Cc: Hans Verkuil <hverkuil@kernel.org>, 
 Sergey Senozhatsky <senozhatsky@chromium.org>, 
 Nicolas Dufresne <nicolas.dufresne@collabora.com>, 
 linux-media@vger.kernel.org, linux-tegra@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Mauro Carvalho Chehab <mchehab+huawei@kernel.org>, 
 Jerome Berclaz <jerome.berclaz@proton.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=openpgp-sha256; l=3650;
 i=jerome.berclaz@proton.me; s=2026-11; h=from:subject:message-id;
 bh=kJHoU0CMEe6RC59IG7EbFer7MMg05Zf4/IQYTbO464Y=;
 b=owGbwMvMwCVmvC9341tRgSLG02pJDNnqTMt1qgSYVF+GaZb0y+jP3567mSH4zvkLqj9YVOUSP
 KVDubo6SlkYxLgYZMUUWVgbDFPnn2ALKNSfdwhmDisTyBAGLk4BmEh1KyPD7zn+JwN/PvJucli6
 ZOqynQUb3n52OZjacqFw09aSgIoDtxgZJp/+fiHI698J44BNXraLz/32jtOPXKW66tKecyVL5qm
 9ZwUA
X-Developer-Key: i=jerome.berclaz@proton.me; a=openpgp;
 fpr=058031659FC80650712F9EC233BE6DB1ED151072
X-Endpoint-Received: by B4 Relay for jerome.berclaz@proton.me/2026-11 with auth_id=1658
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

tegra_try_coded_fmt() makes every bitstream (OUTPUT) buffer at least 2 MiB.
When the decoder sits behind the SMMU, the buffers use vb2_dma_sg_memops,
i.e. cached pages, and videobuf2 cleans the whole plane for every queued
buffer (once in dma_buf_end_cpu_access() when user space has written the
slice data, once more in __buf_prepare()). With 2 MiB per buffer that is
about 4 MiB of cache maintenance per decoded frame, although a 720p frame
is typically well below 200 KiB.

Use half of a raw 4:2:0 frame as the default minimum instead (704 KiB
at 1280x720, 1.5 MiB at 1920x1080), still aligned to SXE_BUFFER and never
below 256 KiB. User space can still ask for more, now up to 8 MiB,
more than a raw frame at the largest supported size (1920x2032). The old
code took any request up to 2 GiB, and turned larger ones into 2 MiB
only because they overflowed the signed comparison with SZ_2M.

The format set at open is 16x16 and now gets the 256 KiB floor; the
stateless decoder interface has userspace set the coded format with the
stream's resolution before it allocates buffers.

The minimum now follows the resolution, so a resolution change with
OUTPUT buffers allocated (which tegra_s_coded_fmt() allows) keeps the
sizeimage of those buffers rather than reporting a larger one.

Measured on a Microsoft Surface RT (Tegra 30) with GStreamer
v4l2slh264dec on a 720p Constrained Baseline file: the v7/l2c210 clean
and invalidate functions in the decoding thread were about 21% of all CPU
samples before the change.

Signed-off-by: Jerome Berclaz <jerome.berclaz@proton.me>
---
 drivers/media/platform/nvidia/tegra-vde/v4l2.c | 21 +++++++++++++++++++--
 1 file changed, 19 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/nvidia/tegra-vde/v4l2.c b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
index f2ca1c7ed9ba..934e01a80ffc 100644
--- a/drivers/media/platform/nvidia/tegra-vde/v4l2.c
+++ b/drivers/media/platform/nvidia/tegra-vde/v4l2.c
@@ -633,8 +633,9 @@ static int tegra_try_coded_fmt(struct file *file, void *priv,
 	struct v4l2_pix_format_mplane *pix_mp = &f->fmt.pix_mp;
 	struct tegra_ctx *ctx = file_to_tegra_ctx(file);
 	const struct tegra_vde_soc *soc = ctx->vde->soc;
-	int size = pix_mp->plane_fmt[0].sizeimage;
+	unsigned int size = pix_mp->plane_fmt[0].sizeimage;
 	const struct tegra_coded_fmt_desc *desc;
+	unsigned int min_size;
 
 	desc = tegra_find_coded_fmt_desc(ctx, pix_mp->pixelformat);
 	if (!desc) {
@@ -646,7 +647,14 @@ static int tegra_try_coded_fmt(struct file *file, void *priv,
 				       &pix_mp->height,
 				       &desc->frmsize);
 
-	pix_mp->plane_fmt[0].sizeimage = max(ALIGN(size, SXE_BUFFER), SZ_2M);
+	/* half of a raw 4:2:0 frame by default, never below 256 KiB */
+	min_size = ALIGN(pix_mp->width * pix_mp->height * 3 / 4, SXE_BUFFER);
+	min_size = max_t(unsigned int, min_size, SZ_256K);
+
+	/* cap requests at 8 MiB, more than a raw frame at 1920x2032 */
+	size = clamp_t(unsigned int, size, min_size, SZ_8M);
+
+	pix_mp->plane_fmt[0].sizeimage = ALIGN(size, SXE_BUFFER);
 	pix_mp->field = V4L2_FIELD_NONE;
 	pix_mp->num_planes = 1;
 
@@ -691,6 +699,15 @@ static int tegra_s_coded_fmt(struct file *file, void *priv,
 	if (!desc)
 		return -EINVAL;
 
+	/*
+	 * OUTPUT buffers that are already allocated keep their size across
+	 * a resolution change, so keep the sizeimage they were allocated
+	 * with.
+	 */
+	if (vb2_is_busy(vq))
+		f->fmt.pix_mp.plane_fmt[0].sizeimage =
+			ctx->coded_fmt.fmt.pix_mp.plane_fmt[0].sizeimage;
+
 	ctx->coded_fmt_desc = desc;
 	ctx->coded_fmt = *f;
 

-- 
2.53.0

