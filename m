From: Birk Skyum <birk.skyum@pm.me>
Date: Tue, 01 Dec 2026 17:28:06 +0100
Subject: [PATCH 1/2] soundwire: qcom: Take controller IRQ trigger type from
 DT
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261201-qcom-soundwire-rebind-fixes-v1-1-6c31d05f15b3@pm.me>
References: <20261201-qcom-soundwire-rebind-fixes-v1-0-6c31d05f15b3@pm.me>
In-Reply-To: <20261201-qcom-soundwire-rebind-fixes-v1-0-6c31d05f15b3@pm.me>
To: Srinivas Kandagatla <srini@kernel.org>, Vinod Koul <vkoul@kernel.org>, 
 Bard Liao <yung-chuan.liao@linux.intel.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796142486; l=1768;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=LF/5JeV7oEDqa5gLkZ7Ct6nNFm7G7vCpCWMLeyysW8A=;
 b=DKpE96JznzTbSGUQdXcUzkl5kB4k4CxP2bBTD17+a6o3V7mz7JWL4+lzuHdy/raDN9Nn6dbo8
 IqQjL9173l7AGVZvDefdkaKZ6/ErpFvwyRfCnr3CMtnHchgJ8+Qz3+a
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The controller interrupt is requested with IRQF_TRIGGER_RISING even
though every Qualcomm device tree declares it IRQ_TYPE_LEVEL_HIGH. That
request changes the IRQ mapping's trigger type to edge, and it stays
that way after the driver unbinds. The next probe asks for the device
tree's level type, irq_create_fwspec_mapping() refuses with "type
mismatch", of_irq_get() returns 0, and probe fails with -EINVAL,
leaving the sound card gone until reboot.

On a Lenovo Yoga Slim 7x (X1E80100), this triggers whenever the audio
DSP driver reloads (for example after crash recovery or resuming from
hibernation), which unbinds and rebinds the LPASS SoundWire controllers.
Drop the hardcoded IRQF_TRIGGER_RISING flag so the trigger type comes
from firmware.

Fixes: 02efb49aa805 ("soundwire: qcom: add support for SoundWire controller")
Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
 drivers/soundwire/qcom.c | 6 +++++-
 1 file changed, 5 insertions(+), 1 deletion(-)

diff --git a/drivers/soundwire/qcom.c b/drivers/soundwire/qcom.c
index 6e0c5fb10..6dde94e42 100644
--- a/drivers/soundwire/qcom.c
+++ b/drivers/soundwire/qcom.c
@@ -1713,9 +1713,13 @@ static int qcom_swrm_probe(struct platform_device *pdev)
 	ctrl->reg_read(ctrl, SWRM_COMP_HW_VERSION, &ctrl->version);
 	qcom_swrm_set_ee_register_layout(ctrl, data);
 
+	/*
+	 * Take the trigger type from the device tree. Forcing a rising edge
+	 * changes the mapping of a level interrupt, and the next probe after
+	 * an unbind then fails to map it ("type mismatch") and gets IRQ 0.
+	 */
 	ret = devm_request_threaded_irq(dev, ctrl->irq, NULL,
 					qcom_swrm_irq_handler,
-					IRQF_TRIGGER_RISING |
 					IRQF_ONESHOT,
 					"soundwire", ctrl);
 	if (ret) {

-- 
2.56.0

