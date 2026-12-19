From: Peder Bergan <peder.bergan@gmail.com>
Date: Sat, 19 Dec 2026 10:08:54 +0100
Subject: [PATCH] rust: str: optimize ASCII writes in RawFormatter
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261219-perf-bstr-runs-v1-1-cb7ba2f25041@gmail.com>
X-B4-Tracking: v=1; b=H4sIAKVJJmsC/y3MwQ6CMAzG8VchPdvohhj1VYiHtRaZh0naYUgI7
 +6mHn9Nv/8KJhrF4NqsoPKOFl+pwO0a4DGkh2C8F4M/+JPz7oKT6IBkWVHnZNhyy9Qdz4E6D2U
 0qQxx+Qb7288201M410r9oGCCpCHxWE+V+3/PMiZZMmzbB+kV5i2YAAAA
X-Change-ID: 20261219-perf-bstr-runs-3c3cb548ab52
To: Miguel Ojeda <ojeda@kernel.org>
Cc: Boqun Feng <boqun@kernel.org>, Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>, 
 rust-for-linux@vger.kernel.org
X-Mailer: b4 0.16.0
X-Developer-Signature: v=1; a=ed25519-sha256; t=1797671340; l=2242;
 i=peder.bergan@gmail.com; s=kernel-contributions; h=from:subject:message-id;
 bh=VFvqFeEMRBvXFTnih+w6f/bE3VBaOx2zJwCMrIUkwYc=;
 b=NcMClZT4JH3fvCFsPWST8rSm7hmgoKDwx5P9xZOZuLvJ8b1yqAKcItk59Tq6AvWSyoFmySdaQ
 VDzdcORyswdDGAN8IO2rtGFbPn/VWtLV1TTg/6B8WKYant+f48qUNAi
X-Developer-Key: i=peder.bergan@gmail.com; a=ed25519;
 pk=39790pn1YZCulHBoUG1uiQI1Hm01EvhBEa2zVrS/yN0=
X-Endpoint-Received: by B4 Relay for peder.bergan@gmail.com/kernel-contributions with auth_id=1395
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

BStr writes printable bytes one character at a time. On x86-64 with
rustc 1.100.1 the default write_char implementation calls memcpy even
for an ASCII byte.

Encode ASCII separately and bound the copy by the remaining capacity
and the input length. This lets the compiler emit a single byte store
when space is available. Keep counting the full encoded length even
when the output buffer is full.

In an x86-64 KVM guest, formatting the BStr names binder, hwbinder
and vndbinder into RawFormatter took 26-29% less time. Formatting a
representative Binder transaction log line took 4-7% less time.

Signed-off-by: Peder Bergan <peder.bergan@gmail.com>
---
OpenAI Codex assisted with coding and testing.
---
 rust/kernel/str.rs | 11 ++++++++++-
 1 file changed, 10 insertions(+), 1 deletion(-)

diff --git a/rust/kernel/str.rs b/rust/kernel/str.rs
index 6222faacf9d81d..195b24bce87966 100644
--- a/rust/kernel/str.rs
+++ b/rust/kernel/str.rs
@@ -615,13 +615,22 @@ pub fn bytes_written(&self) -> usize {
 }
 
 impl fmt::Write for RawFormatter {
+    // Keep the ASCII write separate so the compiler can replace a one-byte copy with a store.
+    fn write_char(&mut self, c: char) -> fmt::Result {
+        if c.is_ascii() {
+            self.write_str(c.encode_utf8(&mut [0; 1]))
+        } else {
+            self.write_str(c.encode_utf8(&mut [0; 4]))
+        }
+    }
+
     fn write_str(&mut self, s: &str) -> fmt::Result {
         // `pos` value after writing `len` bytes. This does not have to be bounded by `end`, but we
         // don't want it to wrap around to 0.
         let pos_new = self.pos.saturating_add(s.len());
 
         // Amount that we can copy. `saturating_sub` ensures we get 0 if `pos` goes past `end`.
-        let len_to_copy = core::cmp::min(pos_new, self.end).saturating_sub(self.pos);
+        let len_to_copy = s.len().min(self.end.saturating_sub(self.pos));
 
         if len_to_copy > 0 {
             // SAFETY: If `len_to_copy` is non-zero, then we know `pos` has not gone past `end`

---
base-commit: 2938a4ce7d8908f00be484056e9783614de26fc1
change-id: 20261219-perf-bstr-runs-3c3cb548ab52

Best regards,
--  
Peder Bergan <peder.bergan@gmail.com>

