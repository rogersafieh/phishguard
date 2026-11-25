// Minimal declaration for tr46 7.0.0 (CommonJS, ships no types). Only the
// function the server calls is declared; see src/intel/hostname/idna_reference.ts.
declare module 'tr46' {
  interface ToAsciiOptions {
    checkHyphens?: boolean;
    checkBidi?: boolean;
    checkJoiners?: boolean;
    useSTD3ASCIIRules?: boolean;
    transitionalProcessing?: boolean;
    verifyDNSLength?: boolean;
    ignoreInvalidPunycode?: boolean;
  }
  const tr46: {
    toASCII(domainName: string, options?: ToAsciiOptions): string | null;
  };
  export default tr46;
}
