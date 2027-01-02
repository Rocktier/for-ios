import Foundation
import All2MDCore

/// Built-in fictional contract for the Day-0 privacy-shield demo.
/// Names, companies, emails, phones and amounts are invented so redaction
/// can be tried without using a real user file.
public enum DemoContract {
    public static let sourceName = "Mutual NDA (demo).pdf"

    public static let markdown = """
    # Mutual Non-Disclosure Agreement

    This Agreement is entered into on March 14, 2027 between **Northwind Labs Inc.**, 500 Market Street, San Francisco, and **Helios Components GmbH**, Munich.

    ## 1. Confidential Information

    Disclosing Party contact: Sarah Chen, sarah.chen@northwind-labs.com, 415-555-0134.

    Receiving Party contact: Marcus Weber, marcus.weber@helios-components.de, 089-555-0192.

    ## 2. Fees and Payment

    | Milestone | Amount | Due |
    | --- | ---: | --- |
    | Design review | $48,500 | April 15, 2027 |
    | Tooling deposit | $125,000 | May 1, 2027 |
    | Final delivery | $96,000 | June 30, 2027 |

    ## 3. Evaluation License

    Evaluation key: sk-live-9f2c8a7d4e6b1a3c5f7d9e2b

    ## 4. Term

    This Agreement remains in effect for three (3) years from the effective date.
    """
}
