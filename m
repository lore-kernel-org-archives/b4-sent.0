From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 13 Dec 2026 14:45:33 +0800
Subject: [PATCH 1/3] media: venus: hfi: cap the SFR message to the data
 area
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-venus-bounds-v1-1-3e2c1921ffad@gmail.com>
References: <20261213-venus-bounds-v1-0-3e2c1921ffad@gmail.com>
In-Reply-To: <20261213-venus-bounds-v1-0-3e2c1921ffad@gmail.com>
To: Vikash Garodia <vikash.garodia@oss.qualcomm.com>, 
 Dikshita Agarwal <dikshita.agarwal@oss.qualcomm.com>, 
 Bryan O'Donoghue <bod@kernel.org>
Cc: Maoyi Xie <maoyixie.tju@gmail.com>, 
 Dmitry Baryshkov <dmitry.baryshkov@oss.qualcomm.com>, 
 Stanimir Varbanov <stanimir.k.varbanov@gmail.com>, 
 Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>, 
 Mauro Carvalho Chehab <mchehab@kernel.org>, linux-arm-msm@vger.kernel.org, 
 linux-media@vger.kernel.org
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797144332; l=1551;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=mhLm8qTI4muPTq8I/7qTmOcSuQspA89lFWE1OlEQb2U=;
 b=A82EPzRZt1cuGBo5Ih8VzfvW8vt+Ct/5X/ykyLXUV6swucyl0AWTstMxFt0WHbZSnrFMPC8Sm
 ja7rGSBZAhpCeh3D7UG/+zsz2+PO1mwwPqcIdZUh6EkArbXx5gKwG+p
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

venus_sfr_print() caps the message size at ALIGNED_SFR_SIZE, but data[]
starts after the 4-byte buf_size field. If the message has no NUL,
memchr() reads up to 4 bytes past the SFR area and the NUL can be
written there.

Cap the size at ALIGNED_SFR_SIZE minus the header.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under AddressSanitizer. Not tested on hardware.

Fixes: d96d3f30c0f2 ("[media] media: venus: hfi: add Venus HFI files")
Fixes: f4b211714bcc ("media: venus: hfi: add a check to handle OOB in sfr region")
Cc: stable@vger.kernel.org
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/platform/qcom/venus/hfi_venus.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/drivers/media/platform/qcom/venus/hfi_venus.c b/drivers/media/platform/qcom/venus/hfi_venus.c
index e7e4e78a186a..bd3a290270e9 100644
--- a/drivers/media/platform/qcom/venus/hfi_venus.c
+++ b/drivers/media/platform/qcom/venus/hfi_venus.c
@@ -1060,8 +1060,8 @@ static void venus_sfr_print(struct venus_hfi_device *hdev)
 	if (!size)
 		return;
 
-	if (size > ALIGNED_SFR_SIZE)
-		size = ALIGNED_SFR_SIZE;
+	if (size > ALIGNED_SFR_SIZE - sizeof(*sfr))
+		size = ALIGNED_SFR_SIZE - sizeof(*sfr);
 
 	p = memchr(sfr->data, '\0', size);
 	/*

-- 
2.34.1

