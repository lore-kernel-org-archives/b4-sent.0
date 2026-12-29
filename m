From: Christopher Griffin <christophergriffin05@gmail.com>
Subject: [PATCH RFC 0/2] remoteproc: qcom: pas: Hand the extra memory over
 at each start
Date: Tue, 29 Dec 2026 12:04:05 -0600
Message-Id: <20261229-pas-memory-each-start-v1-0-80d492c08c83@gmail.com>
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
X-B4-Tracking: v=1; b=H4sIABX2M2sC/yWMywrCMBAAf6Xs2QUbsA+vgh/Qq3hI0o1doQ920
 6KU/ruxPc7AzApKwqRwzVYQWlh5HBLkpwx8Z4cXIbeJwZxNkRtT42QVe+pH+SJZ36FGKxGrEFr
 nysJf6gCpnYQCf/bvA5r7DZ6H1Nm9ycf/EbbtBxr3kF9+AAAA
X-Change-ID: 20261229-pas-memory-each-start-8ffdbb76c59f
To: Bjorn Andersson <andersson@kernel.org>, 
 Mathieu Poirier <mathieu.poirier@linaro.org>
Cc: linux-arm-msm@vger.kernel.org, linux-remoteproc@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798567445; l=3113;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=92A6frrKJ5pOfGPBOHaNHI2E6KrarohVVGe86Sj1Yq4=;
 b=HlLWsfDh7q+dqdvyxv2lG/VTYEcVFwj7HkK47T6ZEA79/cOTzQjjhimerlQgSj7Ykw5T7lqVS
 LAqaRIIKJv5CpywMxf+nhk/maFfBb6oSOWNvmraMKvVJaja/O2a8WT7
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

On an SDX72 the second start of the modem in one boot reset the whole
system. The driver leaves the extra memory regions of the modem with it
when it stops; the vendor driver takes them back and hands them over
again. Patch 2 does the same, patch 1 only moves two functions.

This is an RFC, because the change was not tested alone, and not in this
form. All tests were on one device, an Inseego FX4200 (SDX72, of the SDX75
family), with 6.18.68 started from RAM by the vendor kernel and with
test-only changes, among them the IPA support for this SoC, which is not
upstream:

 - Without the change: the second start reset the whole system, in 2 of 2
   tries.
 - With this change and the one in the IPA driver named below: no reset in
   2 of 2 tries, but only one of them says something about it.
   In the first, qcom_scm_pas_init_image() for the modem returned -EINVAL
   at the second start, so the modem did not get to the point where the
   reset came before. The cause is not known.
   In the second, the second start worked: the modem registered, carried a
   small data session, ran for 60 s and stopped cleanly.

The other change is "net: ipa: Halt the channels of the modem when it
stops", sent to netdev as an RFC as well. Which of the two is needed is
not known, they were only tested together. The two do not depend on each
other to apply or to build.

The tested code is the same change made in 6.18. This version is compile
tested only, for arm64 with W=1.

Not tested: recovery from a crash, and the other modems with such regions.

Pending work on the same driver, as far as I found it on 2026-12-29:

 - "Don't mask shutdown error with SMEM lock bust" (v2) changes the lines
   next to the ones patch 2 adds in qcom_pas_stop(). Patch 2 keeps the
   result of the shutdown in a variable of its own, so it does not depend
   on that fix.
 - "Enable the SLPI IMU clock" adds functions at the place patch 1 moves
   its two to. That conflict is one of position only.
 - The series for the Nord ADSP clusters changes the start and the stop as
   well. It does not apply to the tree used here, so I did not try both.
 - "firmware: qcom: pas" (v4) does not touch this driver. "Unbind the
   remote processors across hibernation" (RFC) does, but on other lines.

Questions: is it right to do this for every processor with regions that
are not shared, or should it be limited to those it was seen on? And does
anyone know what the secure world expects here?

This work was written with Claude, an AI coding assistant, from the
analysis to the text.

---
Christopher Griffin (2):
      remoteproc: qcom: pas: Move the memory assignment functions up
      remoteproc: qcom: pas: Hand the extra memory over at each start

 drivers/remoteproc/qcom_q6v5_pas.c | 182 ++++++++++++++++++++++---------------
 1 file changed, 109 insertions(+), 73 deletions(-)
---
base-commit: 7ad834322f1d5d4dc923aa6399346b4bfaab19a9
change-id: 20261229-pas-memory-each-start-8ffdbb76c59f

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

