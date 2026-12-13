From: Maoyi Xie <maoyixie.tju@gmail.com>
Date: Sun, 13 Dec 2026 14:45:35 +0800
Subject: [PATCH 3/3] media: venus: pm_helpers: bound the payload loop by
 the array size
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261213-venus-bounds-v1-3-3e2c1921ffad@gmail.com>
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
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797144332; l=1668;
 i=maoyixie.tju@gmail.com; s=20261205; h=from:subject:message-id;
 bh=1QUir+RzOoaQT0qVOBuHQpHy6hVl+ds1Lg2WgpXS4hk=;
 b=tfeHHRN+OjQxuB4vvCznosMUZkIZizmeIg9CHT0d+SDOa0y/LJa/EUFryWioIfN+YSpm1mnoi
 ah3Au0RiC/MB8Liqy8J769W/f99hNC8Osus/sarQxvLYRysaJXXdLnq
X-Developer-Key: i=maoyixie.tju@gmail.com; a=ed25519;
 pk=ydzJ0f1uQvj5L6EhJ06HNQgqdJc9AbK3VpVFt+TW8R8=
X-Endpoint-Received: by B4 Relay for maoyixie.tju@gmail.com/20261205 with auth_id=1755
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

load_scale_v4() reads inst->payloads[], which has 32 entries, up to
inst->num_input_bufs. On HFI v4, when the firmware asks for more than
32 input buffers, VIDIOC_REQBUFS fails, but num_input_bufs keeps that
count. Freeing the buffers of the failed request releases the session,
and the loop then reads past the array.

Stop the loop at the end of the array.

Found with a CodeQL-based static analysis tool. Reproduced in a
userspace harness under UBSan and AddressSanitizer. Not tested on
hardware.

Fixes: fd1ee315dcd4 ("media: venus: cache vb payload to be used by clock scaling")
Cc: stable@vger.kernel.org
Co-developed-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Praveen Kakkolangara <praveen.kakkolangara@aumovio.com>
Signed-off-by: Maoyi Xie <maoyixie.tju@gmail.com>
---
I used an LLM to help write the harness and this patch.
---
 drivers/media/platform/qcom/venus/pm_helpers.c | 3 ++-
 1 file changed, 2 insertions(+), 1 deletion(-)

diff --git a/drivers/media/platform/qcom/venus/pm_helpers.c b/drivers/media/platform/qcom/venus/pm_helpers.c
index e88e66be4f6d..bcd199f94907 100644
--- a/drivers/media/platform/qcom/venus/pm_helpers.c
+++ b/drivers/media/platform/qcom/venus/pm_helpers.c
@@ -1243,7 +1243,8 @@ static int load_scale_v4(struct venus_inst *inst)
 	struct dev_pm_opp *opp;
 	int i, ret = 0;
 
-	for (i = 0; i < inst->num_input_bufs; i++)
+	for (i = 0; i < min_t(unsigned int, inst->num_input_bufs,
+			      ARRAY_SIZE(inst->payloads)); i++)
 		filled_len = max(filled_len, inst->payloads[i]);
 
 	if (inst->session_type == VIDC_SESSION_TYPE_DEC && !filled_len)

-- 
2.34.1

