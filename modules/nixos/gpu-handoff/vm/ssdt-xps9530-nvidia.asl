/*
 * Guest ACPI table for the Windows VM (passed with QEMU's -acpitable).
 *
 * 1. _ROM on the passed-through GPU. A muxless ("3D controller") laptop GPU's
 *    driver reads its vBIOS through this ACPI method, not from the PCI ROM BAR.
 *    On the real laptop it lives at something like \_SB.PC00.PEG1.PEGP; in the
 *    VM we serve the vBIOS file from QEMU's fw_cfg, given to QEMU with:
 *      -fw_cfg name=opt/com.imposiblaa/nvidia-rom,file=<vbios.rom>
 * 2. A battery and an AC adapter. Mobile NVIDIA drivers give Code 43 when the
 *    machine has no battery; "on AC" lets them run at full power.
 *
 * The GPU path below assumes win11.xml's layout: a pcie-root-port at guest
 * 00:1c.0 (QEMU names it SE0: 0x1c << 3 = 0xE0) with the GPU at slot 0 behind
 * it (S00). If you move the GPU, recompute the name, and check it in the guest
 * (in a Linux live ISO: `acpidump`, or `lspci -tv` for the slot).
 *
 * Adapted from lion328's / Nathan Higley's fw_cfg _ROM table.
 * Build: iasl ssdt-xps9530-nvidia.asl   (makes ssdt-xps9530-nvidia.aml)
 */
DefinitionBlock ("", "SSDT", 1, "CHIP", "NVLAPTOP", 0x00000001)
{
    External (\_SB.PCI0, DeviceObj)
    External (\_SB.PCI0.FWCF, DeviceObj)
    External (\_SB.PCI0.SE0, DeviceObj)
    External (\_SB.PCI0.SE0.S00, DeviceObj)

    Scope (\_SB.PCI0.SE0.S00)
    {
        Name (FWIT, Zero)               // fw_cfg file looked up?
        Name (FSLC, Zero)               // its fw_cfg selector (0 = not found)
        Name (FSIZ, Zero)               // its size in bytes
        Name (FPOS, Ones)               // stream position after the last read; Ones = unknown
        Name (FSKP, Zero)               // sink for skipped bytes

        OperationRegion (FWIO, SystemIO, 0x0510, 0x02) // fw_cfg I/O ports
        Field (FWIO, WordAcc, Lock, Preserve)
        {
            FSEL,   16                  // selector (writing it rewinds the stream)
        }
        Field (FWIO, ByteAcc, Lock, Preserve)
        {
            Offset (0x01),
            FDAT,   8                   // data: each read returns the next byte
        }

        Method (RWRD, 0, Serialized)    // big-endian word
        {
            Local0 = (FDAT << 0x08)
            Local0 |= FDAT
            Return (Local0)
        }

        Method (RDWD, 0, Serialized)    // big-endian dword
        {
            Local0 = (RWRD () << 0x10)
            Local0 |= RWRD ()
            Return (Local0)
        }

        Method (RBUF, 1, Serialized)    // read Arg0 bytes
        {
            Local0 = Buffer (Arg0) {}
            For (Local1 = Zero, (Local1 < Arg0), Local1++)
            {
                Local0 [Local1] = FDAT
            }
            Return (Local0)
        }

        // Find fw_cfg file Arg0; return its selector in Arg1 and size in Arg2.
        Method (FISL, 3, Serialized)
        {
            FSEL = 0x19                 // FW_CFG_FILE_DIR
            Local0 = RDWD ()            // file count
            For (Local1 = Zero, (Local1 < Local0), Local1++)
            {
                Local2 = RDWD ()        // size
                Local3 = RWRD ()        // selector
                RWRD ()                 // reserved
                Local4 = ToString (RBUF (0x38), Ones) // 56-byte name
                If ((Arg0 == Local4))
                {
                    Arg1 = Local3
                    Arg2 = Local2
                    Break
                }
            }
        }

        Method (FLOC, 0, Serialized)    // look the vBIOS file up once
        {
            If (!FWIT)
            {
                FWIT = One
                If (CondRefOf (\_SB.PCI0.FWCF))
                {
                    Local0 = Zero
                    Local1 = Zero
                    FISL ("opt/com.imposiblaa/nvidia-rom", RefOf (Local0), RefOf (Local1))
                    FSLC = Local0
                    FSIZ = Local1
                }
                FPOS = Ones             // FISL moved the stream
            }
        }

        // Arg0 offset, Arg1 length (at most 4 KiB). The driver reads the vBIOS
        // in order, 4 KiB at a time, so each call continues the fw_cfg stream
        // where the last one stopped: every call stays short. (Reading the whole
        // image in one call, as older versions of this table did, hits the AML
        // loop timeout on a ~1 MB vBIOS and then serves zeros.)
        Method (_ROM, 2, Serialized)
        {
            FLOC ()
            Local0 = Arg1
            If ((Local0 > 0x1000))
            {
                Local0 = 0x1000
            }
            Local1 = Buffer (Local0) {} // zero-filled reply
            If (((FSLC == Zero) || (Arg0 >= FSIZ)))
            {
                Return (Local1)
            }
            Local2 = (FSIZ - Arg0)      // bytes left in the file
            If ((Local2 > Local0))
            {
                Local2 = Local0
            }
            If ((FPOS != Arg0))         // not sequential: rewind and skip ahead
            {
                FSEL = FSLC
                For (Local3 = Zero, (Local3 < Arg0), Local3++)
                {
                    FSKP = FDAT
                }
            }
            For (Local3 = Zero, (Local3 < Local2), Local3++)
            {
                Local1 [Local3] = FDAT
            }
            FPOS = (Arg0 + Local2)
            Return (Local1)
        }
    }

    Scope (\_SB)
    {
        Device (AC0)                    // AC adapter, always plugged in
        {
            Name (_HID, "ACPI0003")
            Name (_UID, Zero)
            Name (_PCL, Package () { \_SB })
            Method (_PSR, 0, NotSerialized) { Return (One) }
            Method (_STA, 0, NotSerialized) { Return (0x0F) }
        }

        Device (BAT0)                   // battery, always full
        {
            Name (_HID, EisaId ("PNP0C0A"))
            Name (_UID, One)
            Name (_PCL, Package () { \_SB })
            Method (_STA, 0, NotSerialized) { Return (0x1F) }
            Method (_BIF, 0, NotSerialized)
            {
                Return (Package ()
                {
                    One,            // power unit: mA / mAh
                    0x1770,         // design capacity 6000
                    0x1770,         // last full charge 6000
                    One,            // rechargeable
                    0x2EE0,         // design voltage 12000 mV
                    0x0258,         // warning level
                    0x012C,         // low level
                    0x3C,           // granularity 1
                    0x3C,           // granularity 2
                    "VM Battery",   // model
                    "0001",         // serial
                    "LION",         // type
                    "QEMU"          // OEM
                })
            }
            Method (_BST, 0, NotSerialized)
            {
                Return (Package ()
                {
                    Zero,           // not charging or discharging
                    Zero,           // rate
                    0x1770,         // remaining capacity: full
                    0x2EE0          // voltage
                })
            }
        }
    }
}
