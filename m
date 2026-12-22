From: Zaid Al Shareef <zillowez@proton.me>
Date: Tue, 22 Dec 2026 17:43:16 +0300
Subject: [PATCH 2/2] x86/boot/KASLR: Keep the kernel below 4 GiB on 32-bit
 EFI firmware
MIME-Version: 1.0
Content-Type: text/plain; charset="utf-8"
Content-Transfer-Encoding: 7bit
Message-Id: <20261222-x86-efi-mixed-fixes-v1-2-80ec5efaa978@proton.me>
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
X-Developer-Signature: v=1; a=openpgp-sha256; l=2754; i=zillowez@proton.me;
 h=from:subject:message-id; bh=6v1fPe2PcjUwr+bDC+5fsBA5KXKXwffgGR9tSxHBvEQ=;
 b=owGbwMvMwCW2Q1y7tq7yKhvjabUkhmytnv6eQ+y/Oo8cO5duveyPwfIdIn+bPfZ4/U5QV008e
 VmvSFi+o5SFQYyLQVZMkUX+6nL3W4HSgbpl/Vowc1iZQIYwcHEKwEQyrzL8j7nYxWUlPm/JNeeP
 oksbstIP6yyNuc7897rtFpGTU2fdPsbwV+RSMaPX490ztvCIxaYzsapPu3/zdcmswy0/dI84X2L
 T4wMA
X-Developer-Key: i=zillowez@proton.me; a=openpgp;
 fpr=1FD5A747DA511B512D768F2AB8172B7D7E79D506
X-Endpoint-Received: by B4 Relay for zillowez@proton.me/default with auth_id=1965
List-Id: B4 Relay Submissions <b4-sent.feeds.kernel.org>

In EFI mixed mode, __efi64_thunk() gives the 32-bit firmware the physical
address of the kernel's return trampoline to return to, of which only the
low 32 bits fit. The kernel image therefore has to be below 4 GiB.

When the boot loader does not go through the EFI stub, the decompressor
picks the physical address, anywhere up to MAXMEM. GRUB 2.16's i386-efi
linux loader does so. With RAM above 4 GiB, the kernel may land there,
and the first call, SetVirtualAddressMap(), returns to the truncated
address:

  kernel tried to execute NX-protected page - exploit attempt? (uid: 0)
  BUG: unable to handle page fault for address: 000000000482c479
  RIP: 0008:0x482c479
  Kernel panic - not syncing: Attempted to kill the idle task!

This happens before a console is up, so the screen just stays black.

In QEMU with IA32 OVMF and 8 GiB of RAM, 5 of 9 boots crashed: the 5 that
had placed the kernel above 4 GiB, and none of the other 4. With nokaslr,
9 of 9 boots worked.

Limit the physical address to 4 GiB when the firmware is 32-bit.

The cause was found, and the patch and this changelog were written, with
the help of an AI coding assistant (Claude Opus 5.5 in Claude Code),
while debugging a distribution's 32-bit UEFI boot test.

Fixes: ed9f007ee684 ("x86/KASLR: Extend kernel image physical address randomization to addresses larger than 4G")
Cc: stable@vger.kernel.org
Signed-off-by: Zaid Al Shareef <zillowez@proton.me>
---
 arch/x86/boot/compressed/kaslr.c | 15 +++++++++++++++
 1 file changed, 15 insertions(+)

diff --git a/arch/x86/boot/compressed/kaslr.c b/arch/x86/boot/compressed/kaslr.c
index 29015381..ee3c0326 100644
--- a/arch/x86/boot/compressed/kaslr.c
+++ b/arch/x86/boot/compressed/kaslr.c
@@ -857,6 +857,19 @@ static unsigned long find_random_virt_addr(unsigned long minimum,
 	return random_addr * CONFIG_PHYSICAL_ALIGN + minimum;
 }
 
+/*
+ * Whether 32-bit EFI firmware booted the kernel. Runtime services calls then
+ * return to the kernel's physical address, which 32-bit firmware only knows
+ * the low 32 bits of, so the kernel has to stay below 4 GiB.
+ */
+static bool booted_from_efi32(void)
+{
+	char *signature = (char *)&boot_params_ptr->efi_info.efi_loader_signature;
+
+	return IS_ENABLED(CONFIG_EFI_MIXED) &&
+	       !strncmp(signature, EFI32_LOADER_SIGNATURE, 4);
+}
+
 /*
  * Since this function examines addresses much more numerically,
  * it takes the input and output pointers as 'unsigned long'.
@@ -878,6 +891,8 @@ void choose_random_location(unsigned long input,
 
 	if (IS_ENABLED(CONFIG_X86_32))
 		mem_limit = KERNEL_IMAGE_SIZE;
+	else if (booted_from_efi32())
+		mem_limit = SZ_4G;
 	else
 		mem_limit = MAXMEM;
 

-- 
2.56.1

