From: Birk Skyum <birk.skyum@pm.me>
Subject: [PATCH 0/2] soundwire: qcom: Fix IRQ trigger and runtime PM
 teardown on controller rebind
Date: Tue, 01 Dec 2026 17:28:05 +0100
Message-Id: <20261201-qcom-soundwire-rebind-fixes-v1-0-6c31d05f15b3@pm.me>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAC/yXMQQrCMBBG4auUWTvQRNTWq4iLJvmrI5jojFWh9
 O5GXX48eDMZVGC0b2ZSPMWk5Aq3aiieh3wCS6om3/qt863jeyxXtjLl9BIFK4LkxKO8YbzZ9es
 hdl0/Bk/1cFP8Qh0cjn/bFC6Ij++SluUD/oHrGH8AAAA=
X-Change-ID: 20261201-qcom-soundwire-rebind-fixes-5793ac889fb2
To: Srinivas Kandagatla <srini@kernel.org>, Vinod Koul <vkoul@kernel.org>, 
 Bard Liao <yung-chuan.liao@linux.intel.com>, 
 Pierre-Louis Bossart <pierre-louis.bossart@linux.dev>
Cc: linux-sound@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Birk Skyum <birk.skyum@pm.me>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796142486; l=1125;
 i=birk.skyum@pm.me; s=20261201; h=from:subject:message-id;
 bh=NKXHVqAyWqT153s/90WdYfNv66upj2w/5pxBsu+Jbo4=;
 b=DAw+bxWmYCtmQzgAjXu/KuW1f0MX/naz30xqXYxmdd4zF7ChrUNMjOnAL1+WIG41fBza69+O8
 Rj8asVBhIKdDcH79gHd8U7VutyPymfjIuPQQ0bR7gJU8WciD/CNvASe
X-Developer-Key: i=birk.skyum@pm.me; a=ed25519;
 pk=larBsKApouuUWo4r/sm8B5rrJR9lnlpxuR0Cc29nYu8=
X-Endpoint-Received: by B4 Relay for birk.skyum@pm.me/20261201 with auth_id=1710
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Two fixes for unbinding and rebinding Qualcomm SoundWire controllers
(for example when the audio DSP restarts after crash recovery, driver
reload, or hibernation on Snapdragon X1 laptops):

1. Stop forcing IRQF_TRIGGER_RISING when requesting the controller IRQ
   so level-triggered DT interrupts do not fail to remap on rebind.
2. Disable runtime PM and autosuspend in qcom_swrm_remove() and gate
   hclk release on runtime PM status so unbind does not double-disable
   hclk and rebind does not oops in swrm_runtime_resume().

Tested on a Lenovo Yoga Slim 7x (X1E80100) across ADSP reloads and
five consecutive hibernation cycles.

Signed-off-by: Birk Skyum <birk.skyum@pm.me>
---
Birk Skyum (2):
      soundwire: qcom: Take controller IRQ trigger type from DT
      soundwire: qcom: Balance runtime PM and hclk in remove

 drivers/soundwire/qcom.c | 21 +++++++++++++++++++--
 1 file changed, 19 insertions(+), 2 deletions(-)
---
base-commit: ef922b721a5e99348fc1f5801fdeb427ee14ee9f
change-id: 20261201-qcom-soundwire-rebind-fixes-5793ac889fb2

Best regards,
--  
Birk Skyum <birk.skyum@pm.me>

