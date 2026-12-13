From: Yong Zhang <zy349931@163.com>
Subject: [PATCH v6 0/2] soc: qcom: apr: let drivers install their callback
 when ready
Date: Mon, 14 Dec 2026 07:57:18 +0800
Message-Id: <20261214-apr-v6-v6-0-6c5aa5104206@163.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/x3MQQqAIBAF0KsMf62QJkZeJVpYjjWbCoUIpLsHv
 QO8hspFuCJQQ+FbqpwHAnlFWPd4bKwlIRBsZ72xxul4FX17bf0y5mVIrusHKMJVOMvzR9P8vh/
 fiukwWAAAAA==
X-Change-ID: 20261214-apr-v6-26b9fb7d4037
To: broonie@kernel.org, srini@kernel.org, andersson@kernel.org
Cc: Yong Zhang <zy349931@163.com>, linux-kernel@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797206504; l=1538;
 i=zy349931@163.com; s=20261214; h=from:subject:message-id;
 bh=BHtoWBta0KFWcfnKM7CPUmXEG96GhhqPONpG2l02oCM=;
 b=zjI3mVigpIkW+gdcEQ6WF1YsBB/zb06yBBRF46dpdnYorshD1macW1GBp5kK+w32v4KCLDN4K
 aWitqd+H91zDFSe2CrdacE5eWaoX0oeyp+akxI4LVnGZdwi251yDZFL
X-Developer-Key: i=zy349931@163.com; a=ed25519;
 pk=hK76ZUNMQCDoS1asHLzFDYD4z4nK3TOXKcb30dSPTVI=
X-Endpoint-Received: by B4 Relay for zy349931@163.com/20261214 with auth_id=1867
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

The APR bus installs a driver's service callback only after its probe
returns, so a reply to a command sent from probe is dropped.  q6apm sends
APM_CMD_GET_SPF_STATE from apm_probe() and waits five seconds for the
reply on every boot.

Patch 1 adds gpr_set_callback(), which publishes the callback with release
semantics and drains the receive workqueue only when an installed callback
is removed.  The core uses it for the probe failure, remove and fallback
paths.  Patch 2 makes q6apm install its callback once its driver data is in
place, before sending the query, and publish the q6apm pointer to
q6apm_is_adsp_ready() only afterwards.

Tested on the Xiaomi Pad 6S Pro (sm8550): the query is answered while the
driver is probing and the boot no longer waits for the timeout.

Changes in v6:
  - Clear the callback with xchg_release() and drain the receive
    workqueue only when an installed callback is removed.

Signed-off-by: Yong Zhang <zy349931@163.com>
---
Yong Zhang (2):
      soc: qcom: apr: add a helper to publish the service callback
      ASoC: qcom: q6apm: install the callback once the driver data is ready

 drivers/soc/qcom/apr.c       | 48 ++++++++++++++++++++++++++++++++++++++++----
 include/linux/soc/qcom/apr.h |  2 ++
 sound/soc/qcom/qdsp6/q6apm.c | 24 ++++++++++++++++++----
 3 files changed, 66 insertions(+), 8 deletions(-)
---
base-commit: 09a36f3815fa2b8b490d085bd52abe1817fe9b25
change-id: 20261214-apr-v6-26b9fb7d4037

Best regards,
-- 
Yong Zhang <zy349931@163.com>

