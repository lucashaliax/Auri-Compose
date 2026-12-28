// Escreve o alias e o bookmark de um arquivo, para o Finder achar o fundo do DMG. Uso: apelido arquivo saida-alias saida-bookmark
#import <Foundation/Foundation.h>
#import <CoreServices/CoreServices.h>
int main(int n, char **a) { @autoreleasepool {
    FSRef r; AliasHandle h = NULL;
    if (FSPathMakeRef((const UInt8 *)a[1], &r, NULL) != noErr || FSNewAlias(NULL, &r, &h) != noErr || !h) return 1;
    [[NSData dataWithBytes:*h length:GetAliasSize(h)] writeToFile:@(a[2]) atomically:YES];
    NSData *b = [[NSURL fileURLWithPath:@(a[1])] bookmarkDataWithOptions:0 includingResourceValuesForKeys:nil relativeToURL:nil error:nil];
    [b writeToFile:@(a[3]) atomically:YES]; return b ? 0 : 2;
} }
