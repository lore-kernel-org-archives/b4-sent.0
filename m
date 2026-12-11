From: Dickson Wu <dickson.wu@certik.com>
Date: Fri, 11 Dec 2026 05:42:21 +0000
Subject: [PATCH 6.6.y] af_unix: Return immediately when manage_oob()
 returns NULL for 0-length buffer.
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261211-unix-oob-66-v1-1-3cb8db9ca030@certik.com>
X-B4-Tracking: v=1; b=H4sIADyNG2sC/02NwQ7CIBBEf6XZs1sLKlF/xXgAutg1Bgzbmpqm/
 y7oxeO8zLxZQCgzCZybBTK9WDjFEtSmAT/YeCPkvmTQnTZKK4VT5BlTcmgM7g+2cyHsTt3RQlk
 8MwWev7YLmNa0b7j+sEzuTn6splp0VghdttEPFQnFfkzpgZVv/x5gXT/jKgyEogAAAA==
X-Change-ID: 20261211-unix-oob-66-45a0bff3908a
To: stable@vger.kernel.org
Cc: Kuniyuki Iwashima <kuniyu@google.com>, Jakub Kicinski <kuba@kernel.org>, 
 netdev@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796967740; l=1963;
 i=dickson.wu@certik.com; s=dickson-b4; h=from:subject:message-id;
 bh=dkiJ1tuDdRr3uBU4FciJnWEppw+KS3S4Np2sCQiA/3g=;
 b=XA/1Gjcw9IsUZIxQ2eoJfnHzcFltRawT1sdkqSPCCt/yAb5RX061muJcip3T8yOOikwo7lQWL
 JJ+sVYuQOIWCFuw2GzBDPjoD/yZ/doV9515SrxjhUAHQ+Gsk5QVlrTv
X-Developer-Key: i=dickson.wu@certik.com; a=ed25519;
 pk=fxH7FS4FdojeJSGLJzgKdfO51Rvr4EW30yinj2mc1vg=
X-Endpoint-Received: by B4 Relay for dickson.wu@certik.com/dickson-b4 with auth_id=1647
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

From: Kuniyuki Iwashima <kuniyu@google.com>

commit 6e5ee08eb5858d175da6768d75d163817b6a9d4a upstream.

Fahad Alharbi reported that recv(0, MSG_PEEK) triggers busy-wait
in unix_stream_read_generic() if recv() is blocking and the last
skb in the queue is MSG_OOB skb.

In such a situation, TCP returns 0 immediately regardless of
blocking or non-blocking.

Let's follow the behaviour.

Fixes: 314001f0bf92 ("af_unix: Add OOB support")
Reported-by: Fahad Alharbi <fahad@codepure.com>
Signed-off-by: Kuniyuki Iwashima <kuniyu@google.com>
Link: https://patch.msgid.link/20260902202202.892676-3-kuniyu@google.com
Signed-off-by: Jakub Kicinski <kuba@kernel.org>
Signed-off-by: Dickson Wu <dickson.wu@certik.com>
---
Clean cherry-pick. 6.12.y and 6.18.y already have this fix.

Tested on v6.6.164:
- x86_64 W=1 build of net/unix/af_unix.o, base vs patched, no new
  warnings
- base and patched kernels under QEMU/KVM: a zero-length MSG_OOB peek
  hangs on the base kernel and returns 0 on the patched one. The
  existing test_unix_oob selftest timed out on both kernels, so it
  gives no result either way.

The backport and the test runs were prepared with AI coding tools
(OpenAI Codex agents, with review by Claude). I went over the result
before signing off.
---
 net/unix/af_unix.c | 2 +-
 1 file changed, 1 insertion(+), 1 deletion(-)

diff --git a/net/unix/af_unix.c b/net/unix/af_unix.c
index 8aa73ccdf67a..dad46d994bcf 100644
--- a/net/unix/af_unix.c
+++ b/net/unix/af_unix.c
@@ -2795,7 +2795,7 @@ static int unix_stream_read_generic(struct unix_stream_read_state *state,
 #if IS_ENABLED(CONFIG_AF_UNIX_OOB)
 		if (skb) {
 			skb = manage_oob(skb, &last, sk, flags, copied);
-			if (!skb && copied) {
+			if (!skb && (copied || !state->size)) {
 				unix_state_unlock(sk);
 				break;
 			}

---
base-commit: 5988c32aec6c8c13172e7cbec889a6f68e1baf6c
change-id: 20261211-unix-oob-66-45a0bff3908a

Best regards,
--  
Dickson Wu <dickson.wu@certik.com>

