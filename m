From: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
Date: Sun, 20 Dec 2026 13:04:08 +0200
Subject: [PATCH 2/3] KVM: x86: Don't read the destination of SLDT and STR
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261220-kvm-emulate-store-sreg-v1-2-60d4c67cf162@ahmedabdelfattah.dev>
References: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
In-Reply-To: <20261220-kvm-emulate-store-sreg-v1-0-60d4c67cf162@ahmedabdelfattah.dev>
To: Sean Christopherson <seanjc@google.com>, 
 Paolo Bonzini <pbonzini@redhat.com>
Cc: Nadav Amit <nadav.amit@gmail.com>, kvm@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797764648; l=1382;
 i=me@ahmedabdelfattah.dev; s=20261106; h=from:subject:message-id;
 bh=EET4I0Hljk+TgtbNDiy66cEmsKCzVrjNXtWVI7f7l6k=;
 b=nLqU3ly0aR5/UE5xqoo+YA7IH9R+fp3Qc/M7cdSIgbvhtx+EwwMQMqFAy/0Fx7QX8SAfhL4tP
 faB05aKDSepB0woRpshU/cpSn5SBUqFHOu8vNz/95KHDsDuxNtaw9v1
X-Developer-Key: i=me@ahmedabdelfattah.dev; a=ed25519;
 pk=DHEHKU4PddrkJ/iYMZpwyyXsFyIQ6ySjTttKLrt9YqI=
X-Endpoint-Received: by B4 Relay for me@ahmedabdelfattah.dev/20261106 with auth_id=1438
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Mark SLDT and STR as Mov in the emulator's opcode table, so that the
emulator writes their destination without reading it first.

Without Mov, x86_emulate_insn() reads a memory destination using the
operand size, i.e. four or eight bytes, before em_store_sreg() limits the
store to two bytes.  If the 16-bit destination is the last two bytes of a
page and the next page isn't present, the emulator injects a #PF that the
CPU doesn't raise, and an MMIO destination gets read before it is written.
MOV from a segment register and SMSW, which also only write their
destination, are already marked Mov.

Fixes: dd307d017b44 ("KVM: x86: emulate sldt and str")
Signed-off-by: Ahmed Abdelfattah <me@ahmedabdelfattah.dev>
---
 arch/x86/kvm/emulate.c | 4 ++--
 1 file changed, 2 insertions(+), 2 deletions(-)

diff --git a/arch/x86/kvm/emulate.c b/arch/x86/kvm/emulate.c
index a31b2ab4c557..6888d8f3ec90 100644
--- a/arch/x86/kvm/emulate.c
+++ b/arch/x86/kvm/emulate.c
@@ -4082,8 +4082,8 @@ static const struct opcode group5[] = {
 };
 
 static const struct opcode group6[] = {
-	II(Prot | DstMem,	   em_sldt, sldt),
-	II(Prot | DstMem,	   em_str, str),
+	II(Prot | DstMem | Mov,	   em_sldt, sldt),
+	II(Prot | DstMem | Mov,	   em_str, str),
 	II(Prot | Priv | SrcMem16, em_lldt, lldt),
 	II(Prot | Priv | SrcMem16, em_ltr, ltr),
 	N, N, N, N,

-- 
2.55.0

