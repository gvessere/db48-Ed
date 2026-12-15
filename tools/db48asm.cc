// db48asm: DB48x's built-in assembler on the PC, for the tests.
//
//   db48asm source.txt program.bin
//
// Built by build.py --test from src/assembler.cc of gvessere/db48x
// (branch built-in-assembler). Exits 0 with the program written, 1 with
// "Line N: message" on stderr, as ASM reports it on the calculator.

#include "assembler.h"
#include <stdio.h>
#include <stdlib.h>

int main(int argc, char **argv)
{
    if (argc != 3)
    {
        fprintf(stderr, "usage: db48asm source.txt program.bin\n");
        return 2;
    }
    FILE *f = fopen(argv[1], "rb");
    if (!f)
    {
        perror(argv[1]);
        return 2;
    }
    fseek(f, 0, SEEK_END);
    long n = ftell(f);
    rewind(f);
    char *src = (char *) malloc(n ? n : 1);
    if (fread(src, 1, n, f) != (size_t) n)
    {
        perror(argv[1]);
        return 2;
    }
    fclose(f);

    size_t ws = assembler::workspace(src, n);
    for (int i = 0; i < 8; i++, ws *= 2)
    {
        uint8_t *work = (uint8_t *) malloc(ws);
        assembler a(src, n, work, ws);
        if (a.assemble())
        {
            FILE *o = fopen(argv[2], "wb");
            if (!o)
            {
                perror(argv[2]);
                return 2;
            }
            fwrite(a.code(), 1, a.size(), o);
            fclose(o);
            return 0;
        }
        if (!a.out_of_space())
        {
            fprintf(stderr, "Line %u: %s\n", a.line(), a.error());
            return 1;
        }
        free(work);
    }
    fprintf(stderr, "db48asm: out of memory\n");
    return 2;
}
