From: Mohammadreza Hendiani <reza@hendiani.de>
Date: Tue, 08 Dec 2026 22:16:31 +0100
Subject: [PATCH] HID: Intel-thc-hid: Intel-thc: Copy every page of a read
 DMA frame
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-sp9-101-thc-sg-copy-v1-1-bfd750976b45@hendiani.de>
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/x3MTQqEMAxA4atI1gaaOvh3FXHhZFLNRksjooh3t
 8zyW7x3g0lSMeiLG5IcarqtGVQWwMu0zoL6ywbvfE3etWixQ3KE+8JoM/IWL2zcp6JvYA5SQy5
 jkqDn/zqMz/MCQ2Oc8WUAAAA=
X-Change-ID: 20261208-sp9-101-thc-sg-copy-70431bfccfe6
To: Even Xu <even.xu@intel.com>, Xinpeng Sun <xinpeng.sun@intel.com>, 
 Jiri Kosina <jikos@kernel.org>, Benjamin Tissoires <bentiss@kernel.org>
Cc: linux-input@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Mohammadreza Hendiani <reza@hendiani.de>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796764597; l=3485;
 i=reza@hendiani.de; s=20261208; h=from:subject:message-id;
 bh=VoHr3mOSgxb5LL0k9Tub7bk5IISU5rkYMfg8UDK6VkE=;
 b=44F0Qc0PU4sBY4JWTQIzfFlx/A7JxsiF6Yc394Ro0J/JDeqjO6nSYJ0ATL/P7qmlTPfwuo8fk
 cRnbVrZHliXCU58NKyztlPP9rJYkmCoH9O5vYHtXXLU3j4H2CWk/F9n
X-Developer-Key: i=reza@hendiani.de; a=ed25519;
 pk=Lr9XL4yor4Ft3kccyRWh4OOCBvUgoohhGf7yQ5DPw+U=
X-Endpoint-Received: by B4 Relay for reza@hendiani.de/20261208 with auth_id=1808
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

read_dma_buffer() passes the number of PRD entries a frame used, as
returned by calc_message_len(), to sg_copy_to_buffer() as the number of
scatterlist entries to copy from. The PRD entries are built from the DMA
segments of the mapped list, while the list has one entry per page. With
an IOMMU, dma_map_sg() may merge pages into one segment, so a frame that
ends in the first PRD entry can span several pages. Only the first page
is then copied, the read fails with "Copied 4096 bytes instead of
requested ...", and the frame is dropped. Frames of up to one page are
not affected. This was seen with the frames of the IPTS mode that is
under review on linux-input; no report for the quickspi or quicki2c
drivers is known.

Copy from all pages of the list instead; mes_len bounds the copy, and
max_packet_size bounds mes_len.

Commit 0e13150c1a13 ("HID: Intel-thc-hid: Intel-thc: fix dma_unmap_sg()
nents value") fixed the same mix-up of pages and segments for the unmap.

Fixes: a688404b2e20 ("HID: intel-thc-hid: intel-thc: Add THC DMA interfaces")
Signed-off-by: Mohammadreza Hendiani <reza@hendiani.de>
---
Found while testing the IPTS mode that is under review on linux-input
(intel-ipts v11), whose frames can be larger than one page. The quickspi
and quicki2c paths read through the same function, so they are affected
whenever a frame is larger than 4 KiB and the IOMMU merged the pages.

Tool use (Documentation/process/generated-content.rst): Claude Code
with Claude Opus 5.5 traced the "Copied 4096 bytes instead of requested"
error to this line, wrote the change and the commit message, searched
intel-thc-hid for the same mix-up of pages and DMA segments (the other
users are correct: the PRD fill walks the segments, the unmap and the
TX copy use the page count), and ran checkpatch and W=1 builds with gcc,
clang and sparse.

I tested this on my Surface Pro 9 together with the intel-ipts v11
series. Without this patch, using the pen dropped frames with
"Copied 4096 bytes instead of requested 4404". With the patch, the
error is gone: touch and pen work, also tested after ten suspend and
resume cycles.

Written with the help of an AI coding assistant (Claude Code).
I reviewed the change and tested it myself.
---
 drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c | 8 +++++++-
 1 file changed, 7 insertions(+), 1 deletion(-)

diff --git a/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c b/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
index c80ef8c2057..28b79094674 100644
--- a/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
+++ b/drivers/hid/intel-thc-hid/intel-thc/intel-thc-dma.c
@@ -640,8 +640,14 @@ static int read_dma_buffer(struct thc_device *dev,
 		return -EMSGSIZE;
 	}
 
+	/*
+	 * nent counts PRD entries, which follow the DMA segments; with an IOMMU
+	 * one segment can span several pages of the CPU list. Walk all pages
+	 * and let mes_len bound the copy.
+	 */
 	sg = read_config->sgls[prd_table_index];
-	ret = sg_copy_to_buffer(sg, nent, read_buff, mes_len);
+	ret = sg_copy_to_buffer(sg, read_config->sgls_nent_pages[prd_table_index],
+				read_buff, mes_len);
 	if (ret != mes_len) {
 		dev_err_once(dev->dev, "Copied %zu bytes instead of requested %zu\n",
 			     ret, mes_len);

---
base-commit: aebb7274476403040d582c61478df8f4a7bf9cd3
change-id: 20261208-sp9-101-thc-sg-copy-70431bfccfe6

Best regards,
-- 
Mohammadreza Hendiani <reza@hendiani.de>

