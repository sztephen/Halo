#import "Calculator.h"

int main(void) {
    @autoreleasepool {
        NSDictionary *examples = @{
            @"8x3" : @"24",
            @"8X3" : @"24",
            @"8*3" : @"24",
            @"8\\*3" : @"24",
            @"8 × 3" : @"24",
            @"25 - 2 + 4" : @"27",
            @"24 ÷ 3 / 2" : @"4",
            @"-3−(-4)" : @"1",
            @"2+3*4" : @"14",
            @"(2+3)*4" : @"20",
            @"(2+3)(4-1)" : @"15",
            @"2(1+2)" : @"6",
            @"2^3^2" : @"512",
            @"2**8" : @"256",
            @"-2^2" : @"-4",
            @"(-2)^2" : @"4",
            @"2^-3" : @"0.125",
            @"2⁻³" : @"0.125",
            @"2¹⁰" : @"1024",
            @"4 squared" : @"16",
            @"(3 + 5)²" : @"64",
            @"√144" : @"12",
            @"sqrt(81)" : @"9",
            @"Sqrt 64" : @"8",
            @"square root of 49" : @"7",
            @"√(3² + 4²)" : @"5",
            @"√(8x3 + 1)" : @"5",
            @"2√16" : @"8",
            @"1/4 + .5" : @"0.75",
            @"0.1+0.2" : @"0.3",
            @"1.2e3 / 40" : @"30",
            @"50% * 200" : @"100",
            @"2π" : @"6.28318530717959",
            @"= 9 + 1" : @"10",
            @"6+2=" : @"8",
            @"-0*2" : @"0",
            @"1/3" : @"0.333333333333333"
        };
        for (NSString *query in examples) {
            NSString *message = nil;
            NSString *answer = HaloCalculate(query, &message);
            if (![answer isEqual:examples[query]] || message) {
                NSLog(@"%@ expected %@ but got %@ (%@)", query, examples[query], answer, message);
                return 1;
            }
        }
        for (NSString *query in
             @[ @"8/0", @"0/0", @"√(-9)", @"(-2)^0.5", @"1e999+1", @"2^2000", @"8*", @"(4+2" ]) {
            NSString *message = nil;
            if (HaloCalculate(query, &message) || !message.length) {
                NSLog(@"Expected feedback for %@", query);
                return 1;
            }
        }
        for (NSString *query in @[
                 @"", @"123", @"wifi", @"8x3.png", @"8GB", @"2026 notes", @"pi.txt", @"Xcode", @"airdrop",
                 @"2+3;open", @"x", @"foo(3)"
             ]) {
            NSString *message = nil;
            if (HaloCalculate(query, &message) || message) {
                NSLog(@"Hijacked search: %@", query);
                return 1;
            }
        }
        for (NSString *query in @[
                 @"2xx3", @"8 + * 2", @"1.2.3+4", @"2 3+4", @"2+3)", @"√()", @"(2+3", @"3+4=7",
                 [@"2+" stringByPaddingToLength:512 withString:@"-" startingAtIndex:0],
                 [@"(" stringByPaddingToLength:10000 withString:@"(" startingAtIndex:0]
             ]) {
            if (HaloCalculate(query, NULL)) {
                NSLog(@"Accepted malformed expression %@", query);
                return 1;
            }
        }
        printf("Calculator passed %lu examples plus error, search and input limit checks.\n", examples.count);
    }
}
