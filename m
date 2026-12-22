From: Zaid Al Shareef <zillowez@proton.me>
Date: Tue, 22 Dec 2026 17:43:15 +0300
Subject: [PATCH 1/2] x86/efi: Allocate the runtime memory map below 4 GiB
 in mixed mode
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-x86-efi-mixed-fixes-v1-1-80ec5efaa978@proton.me>
References: <20261222-x86-efi-mixed-fixes-v1-0-80ec5efaa978@proton.me>
In-Reply-To: <20261222-x86-efi-mixed-fixes-v1-0-80ec5efaa978@proton.me>
To: Ard Biesheuvel <ardb@kernel.org>, x86@kernel.org
Cc: Ilias Apalodimas <ilias.apalodimas@linaro.org>, 
 Thomas Gleixner <tglx@kernel.org>, Ingo Molnar <mingo@redhat.com>, 
 Borislav Petkov <bp@alien8.de>, Dave Hansen <dave.hansen@linux.intel.com>, 
 "H. Peter Anvin" <hpa@zytor.com>, linux-efi@vger.kernel.org, 
 linux-kernel@vger.kernel.org, Zaid Al Shareef <zillowez@proton.me>, 
 stable@vger.kernel.org
X-Mailer: b4 0.14.3
X-Developer-Signature: v=1; a=openpgp-sha256; l=2209; i=zillowez@proton.me;
 h=from:subject:message-id; bh=icnAiC03c5rZIR8kIq3o4HWB7oX63LjyqpwWB6Iidas=;
 b=owGbwMvMwCW2Q1y7tq7yKhvjabUkhmytnv7UR723s0/8mOzVtC778i1mn3/VWn91sh6d+mur3
 CSa8qqko5SFQYyLQVZMkUX+6nL3W4HSgbpl/Vowc1iZQIYwcHEKwEQuhzD805T8ZrF2vuTugocn
 /aR6Wu8qsAdXJ67f1lEV5pJ8/EqAJMP/wGPWi9sL70T3vPr2fknLU5MJ99RONN4QkN3wiSUhblU
 oOwA=
X-Developer-Key: i=zillowez@proton.me; a=openpgp;
 fpr=1FD5A747DA511B512D768F2AB8172B7D7E79D506
X-Endpoint-Received: by B4 Relay for zillowez@proton.me/default with auth_id=1965
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

__efi_enter_virtual_mode() passes the physical address of the map built
by efi_map_regions() to SetVirtualAddressMap(). In mixed mode, the thunk
passes only the low 32 bits of each argument to the 32-bit firmware, but
realloc_pages() allocates the map with GFP_KERNEL, so on a machine with
RAM above 4 GiB it usually ends up where the firmware cannot reach it.
The firmware then takes whatever is at the truncated address for the
map.

As mixed mode maps the runtime regions 1:1, firmware can get away with
this: the pointers it fails to convert are already right. Debian's IA32
OVMF, an EDK2 release build, boots. Builds with assertions enabled do
not: with QEMU's IA32 OVMF (edk2-i386-code.fd, a debug build), a guest
with 4 GiB of RAM or more hangs in SetVirtualAddressMap():

  ASSERT_EFI_ERROR (Status = Not Found)
  ASSERT .../ReportStatusCodeRouterRuntimeDxe.c(358)

It boots with 3 GiB, or with mem=3G.

Allocate the map with __GFP_DMA32 in mixed mode, as
efi_setup_page_tables() already does for the mixed mode stack.

The cause was found, and the patch and this changelog were written, with
the help of an AI coding assistant (Claude Opus 5.5 in Claude Code),
while debugging a distribution's 32-bit UEFI boot test.

Fixes: 4f9dbcfc4029 ("x86/efi: Add mixed runtime services support")
Cc: stable@vger.kernel.org
Signed-off-by: Zaid Al Shareef <zillowez@proton.me>
---
 arch/x86/platform/efi/efi.c | 10 +++++++++-
 1 file changed, 9 insertions(+), 1 deletion(-)

diff --git a/arch/x86/platform/efi/efi.c b/arch/x86/platform/efi/efi.c
index f569d9a7..f5ec2128 100644
--- a/arch/x86/platform/efi/efi.c
+++ b/arch/x86/platform/efi/efi.c
@@ -571,9 +571,17 @@ static void __init efi_merge_regions(void)
 
 static void *realloc_pages(void *old_memmap, int old_shift)
 {
+	gfp_t gfp = GFP_KERNEL;
 	void *ret;
 
-	ret = (void *)__get_free_pages(GFP_KERNEL, old_shift + 1);
+	/*
+	 * The physical address of this map is passed to the firmware, and
+	 * 32-bit firmware only takes the low 32 bits of it.
+	 */
+	if (efi_is_mixed())
+		gfp |= __GFP_DMA32;
+
+	ret = (void *)__get_free_pages(gfp, old_shift + 1);
 	if (!ret)
 		goto out;
 

-- 
2.56.1

