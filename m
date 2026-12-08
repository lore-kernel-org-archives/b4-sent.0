From: Nick Dowsett <nick42d@gmail.com>
Date: Tue, 08 Dec 2026 18:13:39 +0800
Subject: [PATCH v3 1/5] platform/wmi: document ZERO_SIZE_PTR for empty
 output buffers
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261208-rust-wmi-v3-1-d9a4439612ed@gmail.com>
References: <20261208-rust-wmi-v3-0-d9a4439612ed@gmail.com>
In-Reply-To: <20261208-rust-wmi-v3-0-d9a4439612ed@gmail.com>
To: Armin Wolf <W_Armin@gmx.de>, Miguel Ojeda <ojeda@kernel.org>, 
 Boqun Feng <boqun@kernel.org>, Gary Guo <gary@garyguo.net>, 
 =?utf-8?q?Bj=C3=B6rn_Roy_Baron?= <bjorn3_gh@protonmail.com>, 
 Benno Lossin <lossin@kernel.org>, Andreas Hindborg <a.hindborg@kernel.org>, 
 Alice Ryhl <aliceryhl@google.com>, Trevor Gross <tmgross@umich.edu>, 
 Danilo Krummrich <dakr@kernel.org>, 
 Daniel Almeida <daniel.almeida@collabora.com>, 
 Tamir Duberstein <tamird@kernel.org>, 
 Alexandre Courbot <acourbot@nvidia.com>, 
 =?utf-8?q?Onur_=C3=96zkan?= <work@onurozkan.dev>
Cc: platform-driver-x86@vger.kernel.org, rust-for-linux@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Nick Dowsett <nick42d@gmail.com>
X-Mailer: b4 0.15.2
X-Developer-Signature: v=1; a=ed25519-sha256; t=1796724886; l=1825;
 i=nick42d@gmail.com; s=20261127; h=from:subject:message-id;
 bh=LmrFIP5giug2UO8Z0y+WhKIpk/wxvRzS2k859xGNEts=;
 b=T33BTIc1damIZMaujj5zf5u4ngmmha3YG8n3udffERxbiEboaftXi8T4RP9vbt2jfO3UfUnWh
 wxHXF4yqGf1Dmz9YbTiKwwRd8wOwfpJBVHIFe3MgT8Eeo2K/DiCbAH4
X-Developer-Key: i=nick42d@gmail.com; a=ed25519;
 pk=rewGRrQm8GTjt8ii+wLiI2tUWP5gtTF4pntVEMNXrj8=
X-Endpoint-Received: by B4 Relay for nick42d@gmail.com/20261127 with auth_id=1660
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

Documents the invariant on output wmi buffers that data pointer is set to
ZERO_SIZE_PTR when length is zero. This assists with Rust safety proofs.

Signed-off-by: Nick Dowsett <nick42d@gmail.com>
---
 drivers/platform/wmi/core.c | 11 +++++++----
 1 file changed, 7 insertions(+), 4 deletions(-)

diff --git a/drivers/platform/wmi/core.c b/drivers/platform/wmi/core.c
index ec1a51f08e02..f316274518e6 100644
--- a/drivers/platform/wmi/core.c
+++ b/drivers/platform/wmi/core.c
@@ -373,8 +373,9 @@ EXPORT_SYMBOL_GPL(wmidev_evaluate_method);
  * @min_size: Minimum size of the method result data in bytes
  *
  * Invoke a WMI method that returns values, the caller must free the resulting
- * data inside @out using kfree(). Said data is guaranteed to be aligned on a
- * 8-byte boundary. Use wmidev_invoke_procedure() for WMI methods that
+ * data inside @out using kfree(). The data pointer is guaranteed to be 8-byte
+ * aligned and non-null, even when length is zero (in this case, %ZERO_SIZE_PTR
+ * is returned). Use wmidev_invoke_procedure() for WMI methods that
  * return no values.
  *
  * Return: 0 on success or negative error code on failure.
@@ -570,8 +571,10 @@ EXPORT_SYMBOL_GPL(wmidev_block_query);
  * @out: WMI buffer to fill
  * @min_size: Minimum size of the result data in bytes
  *
- * Query a WMI data block, the caller must free the resulting data inside @out
- * using kfree(). Said data is guaranteed to be aligned on a 8-byte boundary.
+ * Query a WMI data block, the caller must free the resulting data inside
+ * @out using kfree(). The data pointer is guaranteed to be 8-byte aligned
+ * and non-null, even when length is zero (in this case, %ZERO_SIZE_PTR is
+ * returned).
  *
  * Return: 0 on success or a negative error code on failure.
  */

-- 
2.56.1

