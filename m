From: Alexandre Rapaille <arapaille@atlr-engineering.com>
Date: Wed, 23 Dec 2026 11:53:48 +0100
Subject: [PATCH] rpmsg: qcom_smd: Don't add pollers to the channel wait
 queue
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261223-smd-poll-uaf-v1-1-9355a2489940@atlr-engineering.com>
X-B4-Tracking: v=1; b=H4sIADuoK2sC/y2NwQqDMBBEf0X23AUTqYX+Sulhk6x1i42SVRHEf
 29ie3zDzJsdlJOwwr3aIfEqKmPMYC4V+J7ii1FCZrC1bY21Deon4DQOAy7Uoavp5pvWB3M1kCd
 T4k62U/d4/lgX92Y/F0dpOFJGlyj6vkQnRt5m/B8YOI4vLVZcFJUAAAA=
X-Change-ID: 20261223-smd-poll-uaf-b0a7c36cd151
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: Loic Poulain <loic.poulain@oss.qualcomm.com>, 
 Stephan Gerhold <stephan@gerhold.net>, linux-remoteproc@vger.kernel.org, 
 linux-arm-msm@vger.kernel.org, linux-kernel@vger.kernel.org, 
 stable@vger.kernel.org, Alexandre Rapaille <arapaille@atlr-engineering.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798023227; l=2206;
 i=arapaille@atlr-engineering.com; s=20261118; h=from:subject:message-id;
 bh=viclZKw6ED13SqVbH5gXxL10A8fOxNO3hrVm6OAkKVM=;
 b=cFmJTptqsYzN0G/QTWh/Cs3F3oj2kNtj8AfknXxs/NhhrPLkuWpRIMvgkNLSIEpBjgw0HSeVH
 7DFMS5Q4gU6Chq2nhh80gUTmLET2Q63jArt1HK3jO/FOG3eyT295Wj3
X-Developer-Key: i=arapaille@atlr-engineering.com; a=ed25519;
 pk=xskH/sIiNU/aZCeGeBB1TK/AuiG3MXlX0m2wMlbMl08=
X-Endpoint-Received: by B4 Relay for arapaille@atlr-engineering.com/20261118 with auth_id=1560
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

A file polling an SMD channel can stay open after the modem stops and
the channel is freed. It is still on the channel's wait queue then, so
removing it writes to freed memory.

On a Fairphone 2, keeping /dev/wwan0at0 in an epoll set during a modem
crash triggers it every time:

  list_del corruption. prev->next should be c5122a9c, but was 6b6b6b6b.
   remove_wait_queue+0x24/0x50
   eventpoll_release_file+0x80/0xe4
   __fput+0x2a0/0x2f0
   sys_close+0x30/0x70

That queue is only woken after a blocking sender asks for it, and
poll() never does. Drop the poll_wait().

Fixes: adaa11b02c34 ("rpmsg: qcom_smd: Implement endpoint "poll"")
Cc: stable@vger.kernel.org
Signed-off-by: Alexandre Rapaille <arapaille@atlr-engineering.com>
---
Tested with epoll and poll() on next-20261221, plus my smem fix [1] and
Loic's patch [2]. His patch uses the same queue but doesn't fix this.

Another thread's blocking write could also wake a poller by accident.
That no longer happens.

virtio_rpmsg_poll() seems to have the same problem, but it needs its
wakeup, so this fix won't work there. I have no hardware to test it.

I used Claude to help find the bug and write this patch.

[1] https://lore.kernel.org/r/20261218-smem-msgram-device-v1-1-7866eb6a692d@atlr-engineering.com
[2] https://lore.kernel.org/r/20261222-wwan-fix-remove-abba-v1-1-b46ee0968956@oss.qualcomm.com
---
 drivers/rpmsg/qcom_smd.c | 3 +--
 1 file changed, 1 insertion(+), 2 deletions(-)

diff --git a/drivers/rpmsg/qcom_smd.c b/drivers/rpmsg/qcom_smd.c
index 7dbe1c6efe41..a76102b7a6ed 100644
--- a/drivers/rpmsg/qcom_smd.c
+++ b/drivers/rpmsg/qcom_smd.c
@@ -997,8 +997,7 @@ static __poll_t qcom_smd_poll(struct rpmsg_endpoint *ept,
 	struct qcom_smd_channel *channel = qsept->qsch;
 	__poll_t mask = 0;
 
-	poll_wait(filp, &channel->fblockread_event, wait);
-
+	/* No poll_wait(): the polling file can outlive the channel */
 	if (qcom_smd_get_tx_avail(channel) > 20)
 		mask |= EPOLLOUT | EPOLLWRNORM;
 

---
base-commit: 742bc5bf1c12d4ca86de3d45fc3347781332dd54
change-id: 20261223-smd-poll-uaf-b0a7c36cd151

Best regards,
--  
Alexandre Rapaille <arapaille@atlr-engineering.com>

