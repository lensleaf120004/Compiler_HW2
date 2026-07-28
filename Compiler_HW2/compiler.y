%{
#include "compiler_common.h"

extern int yylineno;
extern int yylex();
extern FILE *yyin;

void yyerror(const char *s);
int yylex_destroy();

SymbolTable *current_scope = NULL;
int current_scope_level = 0;
int global_address_counter = 0;

void enter_scope();
void exit_scope();
int lookup_symbol_addr(char *name);
char *lookup_symbol_type(char *name);
int lookup_symbol_mutability(char *name);
void insert_symbol_to_table(char *name, char *type, int is_mutable, int lineno);
void create_symbol();
void dump_symbol();
%}



%union {
    int i_val;
    float f_val;
    char *s_val;
}

%token LET MUT NEWLINE
%token INT FLOAT BOOL STR
%token TRUE FALSE
%token GEQ LEQ EQL NEQ LOR LAND
%token ADD_ASSIGN SUB_ASSIGN MUL_ASSIGN DIV_ASSIGN REM_ASSIGN
%token IF ELSE WHILE
%token PRINT PRINTLN
%token FUNC
%token LSHIFT
%token AS

%token <s_val> IDENT
%token <s_val> STRING_LIT
%token <i_val> INT_LIT
%token <f_val> FLOAT_LIT


%type <s_val> Type Expr Factor
%type <s_val> LORExpr LANDExpr EqExpr RelExpr AddExpr MulExpr UnaryExpr ShiftExpr



%left LOR
%left LAND
%left EQL NEQ
%left '<' '>' GEQ LEQ
%left '+' '-'
%left '*' '/' '%'
%right '!' '~'

%start Program

%%

Program
    : GlobalStatementList
;

GlobalStatementList
    : GlobalStatementList GlobalStatement
    | GlobalStatement
;

GlobalStatement
    : FunctionDeclStmt
    | Block
    | NEWLINE
;

FunctionDeclStmt
    : FUNC IDENT '(' ')' { 

            printf("func: %s\n", $2);
            insert_symbol_to_table($2, "func", -1, yylineno); 
        } 
        Block 
        { dump_symbol(); }
;

Block
    : '{' { enter_scope(); } StatementList '}' { exit_scope(); }
;

StatementList
    : StatementList Statement
    | /* empty */
;

Statement
    : VarDeclStmt
    | AssignStmt
    | PrintStmt
    | IfStmt
    | WhileStmt
    | Block
    | NEWLINE
;

VarDeclStmt
    : LET IDENT ':' Type '=' Expr ';' { 
        if (strcmp($4, $6) != 0 && strcmp($6, "undefined") != 0) {
            printf("error:%d: type mismatch: declared %s but assigned %s\n", yylineno, $4, $6);
        }
        insert_symbol_to_table($2, $4, 0, yylineno); 
    }
    | LET MUT IDENT ':' Type '=' Expr ';' { 
        if (strcmp($5, $7) != 0 && strcmp($7, "undefined") != 0) {
            printf("error:%d: type mismatch: declared %s but assigned %s\n", yylineno, $5, $7);
        }
        insert_symbol_to_table($3, $5, 1, yylineno); 
    }
    | LET IDENT ':' Type ';' { insert_symbol_to_table($2, $4, 0, yylineno); }
    | LET MUT IDENT ':' Type ';' { insert_symbol_to_table($3, $5, 1, yylineno); }
    | LET IDENT '=' Expr ';' { insert_symbol_to_table($2, $4, 0, yylineno); }
    | LET MUT IDENT '=' Expr ';' { insert_symbol_to_table($3, $5, 1, yylineno); }
;

AssignStmt
    : IDENT '=' Expr ';' {
        int addr = lookup_symbol_addr($1);
        int is_mutable = lookup_symbol_mutability($1);
        int err_flag = 0;
        if (addr == -1) {
            printf("error:%d: undefined: %s\n", yylineno, $1);
            err_flag = 1;
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                printf("error:%d: invalid operation: ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
                err_flag = 1;
            }
        }
        if (addr != -1 && is_mutable == 0) {
            printf("ASSIGN\n");
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
            err_flag = 1;
        }
        if(!err_flag) { printf("ASSIGN\n"); }
    }
    | IDENT ADD_ASSIGN Expr ';'  {
        int addr = lookup_symbol_addr($1);
        int err_flag = 0;
        if (addr == -1) {
            err_flag = 1;
            printf("error:%d: undefined: %s\n", yylineno, $1);
            
        } else if (lookup_symbol_mutability($1) == 0) {
            err_flag = 1;
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
            
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                err_flag = 1;
                printf("error:%d: invalid operation: ADD_ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
                
            }
        }
        if(!err_flag) { printf("ADD_ASSIGN\n"); }
    }
    | IDENT SUB_ASSIGN Expr ';' {
        int addr = lookup_symbol_addr($1);
        int err_flag = 0;
        if (addr == -1) {
            err_flag = 1;
            printf("error:%d: undefined: %s\n", yylineno, $1);
            
        } else if (lookup_symbol_mutability($1) == 0) {
            err_flag = 1;
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
            
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                err_flag = 1;
                printf("error:%d: invalid operation: SUB_ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
                
            }
        }
        if(!err_flag) { printf("SUB_ASSIGN\n");} 
    }
    | IDENT MUL_ASSIGN Expr ';' {
        int addr = lookup_symbol_addr($1);
        int err_flag = 0;
        if (addr == -1) {
            err_flag = 1;
            printf("error:%d: undefined: %s\n", yylineno, $1);
            
        } else if (lookup_symbol_mutability($1) == 0) {
            err_flag = 1;
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
            
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                err_flag = 1;
                printf("error:%d: invalid operation: MUL_ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
                
            }
        }
        if(!err_flag) { printf("MUL_ASSIGN\n"); }
    }
    | IDENT DIV_ASSIGN Expr ';'  {
        int addr = lookup_symbol_addr($1);
        int err_flag = 0;
        if (addr == -1) {
            err_flag = 1;
            printf("error:%d: undefined: %s\n", yylineno, $1);
            
        } else if (lookup_symbol_mutability($1) == 0) {
            err_flag = 1;
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
        
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                err_flag = 1;
                printf("error:%d: invalid operation: DIV_ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
            }
        }
        if(!err_flag) { printf("DIV_ASSIGN\n"); }
    }
    | IDENT REM_ASSIGN Expr ';'  {
        int addr = lookup_symbol_addr($1);
        int err_flag = 0;
        if (addr == -1) {
            err_flag = 1;
            printf("error:%d: undefined: %s\n", yylineno, $1);
            
        } else if (lookup_symbol_mutability($1) == 0) {
            err_flag = 1;
            printf("error:%d: cannot borrow immutable borrowed content `%s` as mutable\n", yylineno, $1);
            
        } else {
            char *declared_type = lookup_symbol_type($1);
            if (strcmp(declared_type, $3) != 0 && strcmp($3, "undefined") != 0) {
                err_flag = 1;
                printf("error:%d: invalid operation: REM_ASSIGN (mismatched types %s and %s)\n", yylineno, declared_type, $3);
                
            }
        }
        if(!err_flag) { printf("REM_ASSIGN\n"); }
    }
;



PrintStmt
    : PRINTLN '(' IDENT '[' INT_LIT ']' ')' ';' {
          int addr = lookup_symbol_addr($3);
          if (addr == -1) {
              printf("error:%d: undefined: %s\n", yylineno, $3);
          } else {
              printf("IDENT (name=%s, address=%d)\n", $3, addr);
              printf("INT_LIT %d\n", $5);
              printf("PRINTLN array\n");
          }
      }
    | PRINTLN '(' Expr ')' ';' { printf("PRINTLN %s\n", $3); }
    | PRINT   '(' Expr ')' ';' { printf("PRINT %s\n", $3); }
;



IfStmt
    : IF Expr Block { }
    | IF Expr Block ELSE Block { }
;

WhileStmt
    : WHILE Expr Block { }
;

Type
    : INT   { $$ = "i32"; }
    | FLOAT { $$ = "f32"; }
    | BOOL  { $$ = "bool"; }
    | STR   { $$ = "str"; }
    | '&' STR { $$ = "str"; }
    | '[' Type ';' INT_LIT ']' { printf("INT_LIT %d\n", $4); $$ = "array"; }

;

Expr      : LORExpr ;

LORExpr   : LORExpr LOR LANDExpr   { printf("LOR\n"); $$ = "bool"; }
          | LANDExpr
          ;

LANDExpr  : LANDExpr LAND EqExpr   { printf("LAND\n"); $$ = "bool"; }
          | EqExpr
          ;

EqExpr    : EqExpr EQL RelExpr     { 
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: EQL (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("EQL\n"); $$ = "bool";
            }
          | EqExpr NEQ RelExpr     { 
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: NEQ (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("NEQ\n"); $$ = "bool";
            }
          | RelExpr
          ;

RelExpr   : RelExpr '>' ShiftExpr {
                if ((strcmp($1, "undefined") == 0 || strcmp($3, "undefined") == 0) || 
                    (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0)) {
                        printf("error:%d: invalid operation: GTR (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                    printf("GTR\n");
                    $$ = "bool";
            }
          | RelExpr '<' ShiftExpr  {  
            if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                printf("error:%d: invalid operation: LSS (mismatched types %s and %s)\n", yylineno, $1, $3);
            }
                printf("LSS\n");
                $$ = "bool"; 
            }
          | RelExpr GEQ ShiftExpr  { /* printf("GEQ\n"); */ $$ = "bool"; }
          | RelExpr LEQ ShiftExpr  { /* printf("LEQ\n"); */ $$ = "bool"; }
          | ShiftExpr
          ;


ShiftExpr : ShiftExpr LSHIFT AddExpr {
                int is_type_ok = 0;
                if (strcmp($1, "i32") == 0 && strcmp($3, "i32") == 0) is_type_ok = 1;
                if (!is_type_ok) {
                    printf("error:%d: invalid operation: LSHIFT (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("LSHIFT\n");
                $$ = $1;
            }
          | AddExpr
          ;

AddExpr   : AddExpr '+' MulExpr    {
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: ADD (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("ADD\n"); $$ = $1;
            }
          | AddExpr '-' MulExpr    {
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: SUB (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("SUB\n"); $$ = $1;
            }
          | MulExpr
          ;

MulExpr   : MulExpr '*' UnaryExpr  {
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: MUL (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("MUL\n"); $$ = $1;
            }
          | MulExpr '/' UnaryExpr  {
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: DIV (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("DIV\n"); $$ = $1;
            }
          | MulExpr '%' UnaryExpr  {
                if (strcmp($1, $3) != 0 && strcmp($1, "undefined") != 0 && strcmp($3, "undefined") != 0) {
                    printf("error:%d: invalid operation: REM (mismatched types %s and %s)\n", yylineno, $1, $3);
                }
                printf("REM\n"); $$ = $1;
            }
          | UnaryExpr
          ;

UnaryExpr : '!' UnaryExpr          { printf("NOT\n"); $$ = "bool"; }
          | '-' UnaryExpr          { printf("NEG\n"); $$ = $2; }
          | '~' UnaryExpr          { $$ = $2; }
          | Factor
          | UnaryExpr AS Type      {
                if (strcmp($1, $3) == 0) {
                    $$ = $3;
                } else if (strcmp($1, "i32") == 0 && strcmp($3, "f32") == 0) {
                    printf("i2f\n");
                    $$ = "f32";
                } else if (strcmp($1, "f32") == 0 && strcmp($3, "i32") == 0) {
                    printf("f2i\n");
                    $$ = "i32";
                } else {
                    printf("error:%d: invalid cast: %s as %s\n", yylineno, $1, $3);
                    $$ = $3;
                }
            }
          ;

Factor    : INT_LIT    { printf("INT_LIT %d\n", $1); $$ = "i32"; }
          | FLOAT_LIT  { printf("FLOAT_LIT %f\n", $1); $$ = "f32"; }
          | STRING_LIT { printf("STRING_LIT \"%s\"\n", $1); $$ = "str"; }
          | TRUE       { printf("bool TRUE\n"); $$ = "bool"; }
          | FALSE      { printf("bool FALSE\n"); $$ = "bool"; }
          | IDENT      {
                            int addr = lookup_symbol_addr($1);
                            if (addr == -1) {
                                printf("error:%d: undefined: %s\n", yylineno, $1);
                                $$ = "undefined";
                            } else {
                                printf("IDENT (name=%s, address=%d)\n", $1, addr);
                                $$ = lookup_symbol_type($1);
                            }
                        }
          | '(' Expr ')' { $$ = $2; }
          | '[' ArrayInitList ']' { $$ = "array"; }
          | IDENT '[' Expr ']' { 
                // 不印任何東西
                int addr = lookup_symbol_addr($1);
                if (addr == -1) {
                    printf("error:%d: undefined: %s\n", yylineno, $1);
                    $$ = "undefined";
                } else {
                    $$ = "array";
                }
            } 
          

        ;


ArrayInitList
    : Expr               // 第1個元素，Expr會自己印 INT_LIT
    | ArrayInitList ',' Expr   // 逗號分隔，Expr會印
    ;



%%

void yyerror(const char *s) {
    printf("error:%d: %s\n", yylineno, s);
}

int main(int argc, char *argv[]) {
    if (argc == 2) {
        yyin = fopen(argv[1], "r");
    } else {
        yyin = stdin;
    }

    yylineno = 1;

    // 建立全域 scope 0
    current_scope_level = 0;
    current_scope = malloc(sizeof(SymbolTable));
    current_scope->count = 0;
    current_scope->level = current_scope_level;
    current_scope->parent = NULL;
    create_symbol();

    yyparse();

    printf("Total lines: %d\n", yylineno);
    if (current_scope != NULL) free(current_scope);
    if (yyin != NULL && yyin != stdin) {
        fclose(yyin);
    }
    yylex_destroy();
    return 0;
}

void enter_scope() {
    current_scope_level++;
    if (current_scope_level > 0) {
        SymbolTable *new_scope = malloc(sizeof(SymbolTable));
        new_scope->count = 0;
        new_scope->level = current_scope_level;
        new_scope->parent = current_scope;
        current_scope = new_scope;
        create_symbol();
    }
}

void exit_scope() {
    if (current_scope != NULL) {
        if (current_scope->parent != NULL) // 只有非 global scope 才 dump
            dump_symbol();
        SymbolTable *old_scope = current_scope;
        current_scope = current_scope->parent;
        current_scope_level--;
        for (int i = 0; i < old_scope->count; i++) {
            free(old_scope->symbols[i].name);
            free(old_scope->symbols[i].type);
            free(old_scope->symbols[i].func_sig);
        }
        free(old_scope);
    }
}

int lookup_symbol_addr(char *name) {
    SymbolTable *scope = current_scope;
    while (scope != NULL) {
        for (int i = 0; i < scope->count; i++) {
            if (strcmp(scope->symbols[i].name, name) == 0) {
                return scope->symbols[i].address;
            }
        }
        scope = scope->parent;
    }
    return -1;
}

char *lookup_symbol_type(char *name) {
    SymbolTable *scope = current_scope;
    while (scope != NULL) {
        for (int i = 0; i < scope->count; i++) {
            if (strcmp(scope->symbols[i].name, name) == 0) {
                return scope->symbols[i].type;
            }
        }
        scope = scope->parent;
    }
    return "undefined";
}

int lookup_symbol_mutability(char *name) {
    SymbolTable *scope = current_scope;
    while (scope != NULL) {
        for (int i = 0; i < scope->count; i++) {
            if (strcmp(scope->symbols[i].name, name) == 0) {
                return scope->symbols[i].is_mutable;
            }
        }
        scope = scope->parent;
    }
    return -1;
}

void insert_symbol_to_table(char *name, char *type, int is_mutable, int lineno) {
    if (current_scope != NULL && current_scope->count < 100) {
        Symbol *sym = &current_scope->symbols[current_scope->count];
        sym->index = current_scope->count;
        sym->name = strdup(name);
        sym->type = strdup(type);
        sym->is_mutable = is_mutable;
        sym->address = strcmp(type, "func") == 0 ? -1 : global_address_counter++;
        sym->lineno = lineno;
        sym->func_sig = strdup(strcmp(type, "func") == 0 ? "(V)V" : "-");
        current_scope->count++;
        printf("> Insert `%s` (addr: %d) to scope level %d\n", name, sym->address, current_scope_level);
    }
}

void create_symbol() {
    printf("> Create symbol table (scope level %d)\n", current_scope_level);
}

void dump_symbol() {
    printf("\n> Dump symbol table (scope level: %d)\n", current_scope_level);
    printf("%-10s%-10s%-10s%-10s%-10s%-10s%-10s\n",
           "Index", "Name", "Mut", "Type", "Addr", "Lineno", "Func_sig");
    if (current_scope != NULL) {
        for (int i = 0; i < current_scope->count; i++) {
            Symbol* sym = &current_scope->symbols[i];
            printf("%-10d%-10s%-10d%-10s%-10d%-10d%-10s\n",
                   sym->index, sym->name, sym->is_mutable, sym->type,
                   sym->address, sym->lineno, sym->func_sig);
        }
    }
}
