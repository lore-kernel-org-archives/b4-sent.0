From: Christopher Griffin <christophergriffin05@gmail.com>
Date: Tue, 29 Dec 2026 12:04:15 -0600
Subject: [PATCH RFC net-next] net: ipa: Halt the channels of the modem when
 it stops
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261229-ipa-modem-halt-v1-1-e9ce647e61c6@gmail.com>
X-B4-Tracking: v=1; b=H4sIAB72M2sC/yWMQQrCMBREr1L+2g8mmIJuBQ/gtriIzcR+sWlJ0
 lIovbupLt8w762UEAWJLtVKEbMkGUIBdaio7Wx4gcUVJn3UtdL6zDJa7geHnjv7yWyUMfXJWeX
 hqUhjhJflF2zofrvuW0DmgCXT439I0/ONNu9Z2rYvAF9KIYMAAAA=
X-Change-ID: 20261229-ipa-modem-halt-515564da1fef
To: Alex Elder <elder@kernel.org>, Andrew Lunn <andrew+netdev@lunn.ch>, 
 "David S. Miller" <davem@davemloft.net>, Eric Dumazet <edumazet@kernel.org>, 
 Jakub Kicinski <kuba@kernel.org>, Paolo Abeni <pabeni@redhat.com>
Cc: netdev@vger.kernel.org, linux-arm-msm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, 
 Christopher Griffin <christophergriffin05@gmail.com>
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1798567454; l=6374;
 i=christophergriffin05@gmail.com; s=20261024; h=from:subject:message-id;
 bh=GsercoEv4E4QsEW6c7tsttomo9pBlqBGGGFiem4bsjE=;
 b=MltvgBu7flKgrB7pF8vFIsvhV/covW+m8YKp9d9RRaCgzOmQ6/2xbHhbykmTv0AAvP54MG3XC
 OeMSGcK4o2zC3iGbDsy9f9g05hzxYwX5Su66ds0SRTpbTcHp1ExMGg9
X-Developer-Key: i=christophergriffin05@gmail.com; a=ed25519;
 pk=oa9tkTNpiGoFWdGvpDHXLSobApmsh9BfrJRJrRJAvWA=
X-Endpoint-Received: by B4 Relay for christophergriffin05@gmail.com/20261024 with auth_id=1309
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

When the modem stops or crashes, the driver resets the tables and the
memory of the modem, but leaves its GSI channels as they are. Only on
IPA v4.2, where the AP allocates the channels for the modem, are they
halted, and only when the driver is torn down.

The vendor driver halts all channels of the modem at each stop, from IPA
v4.0 on. On older versions it halts only those that carry data from the
IPA to the modem.

Do the same as the last step before the modem is shut off. On an SDX72
(IPA v6.0) five of its ten channels were still running at this point.

Signed-off-by: Christopher Griffin <christophergriffin05@gmail.com>
---
net-next is closed at the moment. This is an RFC and not meant to be
applied yet.

It is an RFC because the change was not tested alone, and not in this
form. All tests were on one device, an Inseego FX4200 (SDX72, of the SDX75
family), with 6.18.68 started from RAM by the vendor kernel and with
test-only changes, among them the support for its IPA v6.0, which is not
upstream:

 - Without the change: the second start of the modem in one boot reset the
   whole system, in 2 of 2 tries.
 - With this change and the one in the remoteproc driver named below: no
   reset in 2 of 2 tries, but only one of them says something about it.
   In the first, the secure world refused the image of the modem with
   -EINVAL at the second start, so the modem did not get to the point where
   the reset came before. The cause is not known.
   In the second, the second start worked: the modem registered, carried a
   small data session, ran for 60 s and stopped cleanly.

The other change is "remoteproc: qcom: pas: Hand the extra memory over at
each start", sent to linux-remoteproc as an RFC as well. Which of the two
is needed is not known, they were only tested together. The two do not
depend on each other to apply or to build.

The tested code is the same change made in 6.18, except that it waited 1 to
2 ms between the tries of a halt command; this version does not. This
version is compile tested only, for arm64 with W=1.

Not tested: a crash of the modem, and any other version of the IPA. This
patch does change what happens on those: from IPA v4.0 on all channels of
the modem are halted when it stops, before that only the ones towards the
modem.

As far as I found it on 2026-12-29, "firmware: qcom: pas" (v4) touches only
ipa_main.c of this driver, and this patch does not change that file.

This work was written with Claude, an AI coding assistant, from the
analysis to the text.
---
 drivers/net/ipa/gsi.c          |  2 +-
 drivers/net/ipa/gsi.h          |  9 +++++++++
 drivers/net/ipa/ipa_endpoint.c | 18 ++++++++++++++++++
 drivers/net/ipa/ipa_endpoint.h |  2 ++
 drivers/net/ipa/ipa_modem.c    |  6 ++++++
 5 files changed, 36 insertions(+), 1 deletion(-)

diff --git a/drivers/net/ipa/gsi.c b/drivers/net/ipa/gsi.c
index 624649484..6d4852695 100644
--- a/drivers/net/ipa/gsi.c
+++ b/drivers/net/ipa/gsi.c
@@ -1822,7 +1822,7 @@ static int gsi_modem_channel_alloc(struct gsi *gsi, u32 channel_id)
 				   GSI_GENERIC_ALLOCATE_CHANNEL, 0);
 }
 
-static void gsi_modem_channel_halt(struct gsi *gsi, u32 channel_id)
+void gsi_modem_channel_halt(struct gsi *gsi, u32 channel_id)
 {
 	u32 retries = GSI_CHANNEL_MODEM_HALT_RETRIES;
 	int ret;
diff --git a/drivers/net/ipa/gsi.h b/drivers/net/ipa/gsi.h
index 9d8e05d95..7b902a12d 100644
--- a/drivers/net/ipa/gsi.h
+++ b/drivers/net/ipa/gsi.h
@@ -198,6 +198,15 @@ int gsi_channel_start(struct gsi *gsi, u32 channel_id);
  */
 int gsi_channel_stop(struct gsi *gsi, u32 channel_id);
 
+/**
+ * gsi_modem_channel_halt() - Halt a GSI channel of the modem
+ * @gsi:	GSI pointer returned by gsi_setup()
+ * @channel_id:	Modem channel to halt
+ *
+ * A channel that is not running is left as it is, without an error.
+ */
+void gsi_modem_channel_halt(struct gsi *gsi, u32 channel_id);
+
 /**
  * gsi_modem_channel_flow_control() - Set channel flow control state (IPA v4.2+)
  * @gsi:	GSI pointer returned by gsi_setup()
diff --git a/drivers/net/ipa/ipa_endpoint.c b/drivers/net/ipa/ipa_endpoint.c
index 0bd9b9fbb..5ec12f637 100644
--- a/drivers/net/ipa/ipa_endpoint.c
+++ b/drivers/net/ipa/ipa_endpoint.c
@@ -596,6 +596,24 @@ void ipa_endpoint_modem_pause_all(struct ipa *ipa, bool enable)
 	}
 }
 
+/* Halt the GSI channels of all modem endpoints; only RX before IPA v4.0 */
+void ipa_endpoint_modem_halt_all(struct ipa *ipa)
+{
+	u32 endpoint_id = 0;
+
+	while (endpoint_id < ipa->endpoint_count) {
+		struct ipa_endpoint *endpoint = &ipa->endpoint[endpoint_id++];
+
+		if (endpoint->ee_id != GSI_EE_MODEM)
+			continue;
+
+		if (endpoint->toward_ipa && ipa->version < IPA_VERSION_4_0)
+			continue;
+
+		gsi_modem_channel_halt(&ipa->gsi, endpoint->channel_id);
+	}
+}
+
 /* Reset all modem endpoints to use the default exception endpoint */
 int ipa_endpoint_modem_exception_reset_all(struct ipa *ipa)
 {
diff --git a/drivers/net/ipa/ipa_endpoint.h b/drivers/net/ipa/ipa_endpoint.h
index e7d8ae6c6..c2aca9a0e 100644
--- a/drivers/net/ipa/ipa_endpoint.h
+++ b/drivers/net/ipa/ipa_endpoint.h
@@ -173,6 +173,8 @@ void ipa_endpoint_modem_hol_block_clear_all(struct ipa *ipa);
 
 void ipa_endpoint_modem_pause_all(struct ipa *ipa, bool enable);
 
+void ipa_endpoint_modem_halt_all(struct ipa *ipa);
+
 int ipa_endpoint_modem_exception_reset_all(struct ipa *ipa);
 
 int ipa_endpoint_skb_tx(struct ipa_endpoint *endpoint, struct sk_buff *skb);
diff --git a/drivers/net/ipa/ipa_modem.c b/drivers/net/ipa/ipa_modem.c
index d84c1dbd3..ff4544329 100644
--- a/drivers/net/ipa/ipa_modem.c
+++ b/drivers/net/ipa/ipa_modem.c
@@ -444,6 +444,12 @@ static void ipa_modem_crashed(struct ipa *ipa)
 	if (ret)
 		dev_err(dev, "error %d zeroing modem memory regions\n", ret);
 
+	/* Flow control is off again.  Drop what the IPA still has for the
+	 * modem, then halt the modem's channels, before it is shut off.
+	 */
+	ipa_endpoint_modem_hol_block_clear_all(ipa);
+	ipa_endpoint_modem_halt_all(ipa);
+
 out_power_put:
 	(void)pm_runtime_put_autosuspend(dev);
 }

---
base-commit: 52ea7895c537e60cb3b6e15831ab729d3f9fac2e
change-id: 20261229-ipa-modem-halt-515564da1fef

Best regards,
--  
Christopher Griffin <christophergriffin05@gmail.com>

