From: Andrea Mastellone <artu72@gmail.com>
Date: Tue, 08 Dec 2026 10:43:00 +0100
Subject: [PATCH v2] Bluetooth: L2CAP: Accept LE Flow Control Credit with
 identifier 0
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-l2cap-le-credits-ident0-v2-1-780a8b035007@gmail.com>
X-B4-Tracking: v=1; b=H4sIAAAAAAAA/4XNTQ6DIBBA4auQWTsNYKXKqvdoXCCMOol/AWPaG
 O7e1At0+xbfOyFRZEpgxQmRDk68LmCFLgT40S0DIQewArTURmlpcNLebTgR+kiB94QcaNkl1ve
 qJFnVD+UdFAK2SD2/L/nVFgJGTvsaP9foUL/63zwUKgym7Luma2oi+Rxmx9PNrzO0OecvxypWd
 b4AAAA=
X-Change-ID: 20261206-l2cap-le-credits-ident0-8453e05871ca
To: Marcel Holtmann <marcel@holtmann.org>, 
 Luiz Augusto von Dentz <luiz.dentz@gmail.com>
Cc: linux-bluetooth@vger.kernel.org, linux-kernel@vger.kernel.org, 
 Kyle Pepper <cochcoder@proton.me>, Andrea Mastellone <artu72@gmail.com>
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796723023; l=3530;
 i=artu72@gmail.com; s=20261206; h=from:subject:message-id;
 bh=y0INKD7odPAVuAdbKJX2cPDZ/ZL4K4KZMpoBfOfq9QQ=;
 b=0dGo6Q0RzoiUTB4dYrYXHIt9bHcqujSAn02RbhFeWQX5UjDVsgu1wZ94c7qz1MIAKekSozWip
 HLMb0B94fwFBpwjY+8nbzoTELUEh7UVzA8BbnzFtGJB5j4KbQBFTKYg
X-Developer-Key: i=artu72@gmail.com; a=ed25519;
 pk=jWLAt9/65Fgvz8ecvhTzVp77J6wfTvGJvODuF5MRSTo=
X-Endpoint-Received: by B4 Relay for artu72@gmail.com/20261206 with auth_id=1772
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Some devices let the identifier of their LE signalling commands wrap
from 0xff to 0x00. Cochlear Nucleus 7 and Nucleus 8 sound processors
do so while streaming over ASHA: they return credits with an LE Flow
Control Credit packet (2 credits every 40 ms), so one packet in 256,
about every 10 seconds, has identifier 0x00.

l2cap_le_sig_channel() drops any command with identifier 0x00 as
corrupted. For LE Flow Control Credit this silently loses the credits:
the host sends fewer packets than the device expects, and after a few
lost packets tx_credits stays at 0, the channel is suspended for good
and send() returns -EAGAIN while the device believes it has granted
credits. The audio stream stalls within minutes.

Identifier 0x00 is not valid, but LE Flow Control Credit has no
response, so the identifier is not needed to process it. The Android
Bluetooth stack does not check the identifier of LE signalling commands
at all, which is why these devices work with phones.

Accept identifier 0x00 for L2CAP_LE_CREDITS only; other commands are
still dropped.

If processing such a packet fails, for example because its channel has
just been closed, log the error as before but do not send a Command
Reject: it would have to echo identifier 0x00.

Tested with an Intel AX210 streaming to both processors. On 7.3.6,
every credit packet that the kernel did not apply (17 of 4231 and 19
of 4842, traced with bpftrace) had identifier 0x00, and a channel
stalled after a lost packet. With this patch on 7.3.7, all 8178 and
8160 credit packets of a 5 minute stream were applied, including 31
and 30 with identifier 0x00, and no stall occurred.

Fixes: fad5fc89594d ("Bluetooth: Add LE flow control discipline")
Signed-off-by: Andrea Mastellone <artu72@gmail.com>
---
Changes in v2:
- Don't send a Command Reject with identifier 0x00 when processing the
  credits fails, e.g. for a channel that was just closed (Sashiko).
- Link to v1: https://lore.kernel.org/r/20261206-l2cap-le-credits-ident0-v1-1-d63fb9b98ee0@gmail.com
---
 net/bluetooth/l2cap_core.c | 12 +++++++++++-
 1 file changed, 11 insertions(+), 1 deletion(-)

diff --git a/net/bluetooth/l2cap_core.c b/net/bluetooth/l2cap_core.c
index edbfb775a..63c784aee 100644
--- a/net/bluetooth/l2cap_core.c
+++ b/net/bluetooth/l2cap_core.c
@@ -6214,7 +6214,13 @@ static inline void l2cap_le_sig_channel(struct l2cap_conn *conn,
 
 	BT_DBG("code 0x%2.2x len %d id 0x%2.2x", cmd->code, len, cmd->ident);
 
-	if (len != skb->len || !cmd->ident) {
+	/* Identifier 0x00 is invalid, but some devices let their identifier
+	 * counter wrap to it. LE Flow Control Credit has no response, so the
+	 * identifier is not needed to process it, and dropping the packet
+	 * loses the credits, which eventually stalls the channel.
+	 */
+	if (len != skb->len ||
+	    (!cmd->ident && cmd->code != L2CAP_LE_CREDITS)) {
 		BT_DBG("corrupted command");
 		goto drop;
 	}
@@ -6225,6 +6231,10 @@ static inline void l2cap_le_sig_channel(struct l2cap_conn *conn,
 
 		BT_ERR("Wrong link type (%d)", err);
 
+		/* A reject must echo the identifier, and 0 is not a valid one */
+		if (!cmd->ident)
+			goto drop;
+
 		rej.reason = cpu_to_le16(L2CAP_REJ_NOT_UNDERSTOOD);
 		l2cap_send_cmd(conn, cmd->ident, L2CAP_COMMAND_REJ,
 			       sizeof(rej), &rej);

---
base-commit: 2892a50b803affec7150e401867f729e9ae17169
change-id: 20261206-l2cap-le-credits-ident0-8453e05871ca

Best regards,
-- 
Andrea Mastellone <artu72@gmail.com>

