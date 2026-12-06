local ls = require("luasnip")
local postfix = require("luasnip.extras.postfix").postfix

return {
    parse({ trig = "class object", priority = 2000, }, [[
class ${1:$TM_FILENAME_BASE} extends ${2:uvm_object};

    `uvm_object_utils_begin($1)
    `uvm_object_utils_end

    function new(string name="$1");
        super.new(name);
    endfunction

    $0
endclass
    ]]),

    parse({ trig = "class component", priority = 2000, }, [[
class ${1:$TM_FILENAME_BASE} extends ${2:uvm_component};

    `uvm_component_utils_begin($1)
    `uvm_component_utils_end

    function new(string name="$1", uvm_component parent=null);
        super.new(name, parent);
    endfunction

    $0
endclass
    ]]),

    parse({ trig = "info", priority = 2000, }, [[
`uvm_info("$1", "$0", ${2:UVM_LOW})
    ]]),

    parse({ trig = "warning", priority = 2000, }, [[
`uvm_warning("$1", "$0")
    ]]),

    parse({ trig = "fatal", priority = 2000, }, [[
`uvm_fatal("$1", "$0")
    ]]),

    parse({ trig = "error", priority = 2000, }, [[
`uvm_error("$1", "$0")
    ]]),

    parse({ trig = "virtual function", priority = 2000, }, [[
virtual function ${1:void} ${2:name}(${3});
    $0
endfunction
    ]]),

    parse({ trig = "function", priority = 2000, }, [[
function ${1:void} ${2:name}(${3});
    $0
endfunction
    ]]),

    parse({ trig = "virtual task", priority = 2000, }, [[
virtual task ${1:name}(${2});
    $0
endtask
    ]]),

    parse({ trig = "task", priority = 2000, }, [[
task ${1:name}(${2});
    $0
endtask
    ]]),

    parse({ trig = "for", priority = 2000, }, [[
for (${1}; ${2}; ${3}) begin
    $0
end
    ]]),

    parse({ trig = "while", priority = 2000, }, [[
while (${1}) begin
    $0
end
    ]]),

    parse({ trig = "if", priority = 2000, }, [[
if (${1}) begin
    $0
end
    ]]),

    parse({ trig = "if else", priority = 2000, }, [[
if (${1}) begin
    $2
end
else begin
    $3
end
$0
    ]]),

    parse({ trig = "else if", priority = 2000, }, [[
else if (${1}) begin
    $2
end
$0
    ]]),

    parse({ trig = "generate", priority = 2000, }, [[
generate
    for (genvar $1; $2; $3) begin
        $0
    end
endgenerate
    ]]),

    parse({ trig = "interface", priority = 2000, }, [[
interface ${1:name} ($2);
    $0
endinterface
    ]]),

    parse({ trig = "enum", priority = 2000, }, [[
typedef enum ${1:int} {
    $0
} ${2:name};
    ]]),

    parse({ trig = "uvm_config_db set", priority = 2000, }, [[
uvm_config_db#(${1:type})::set(${2:this}, "${3:*}", "${4:name}", ${5:value});
    ]]),

    parse({ trig = "uvm_config_db get", priority = 2000, }, [[
uvm_config_db#(${1:type})::get(${2:this}, "$3", "${4:name}", ${5:value});
    ]]),

    parse({ trig = "uvm_field", priority = 2000, }, [[
`uvm_field_${1:type}(${0:var}, UVM_DEFAULT)
    ]]),

    parse({ trig = "uvm_field_enum", priority = 2000, }, [[
`uvm_field_enum(${1:type}, ${0:var}, UVM_DEFAULT)
    ]]),

    parse({ trig = "uvm_object_utils", priority = 2000, }, [[
`uvm_object_utils_begin(${0:type})
`uvm_object_utils_end
    ]]),

    parse({ trig = "uvm_component_utils", priority = 2000, }, [[
`uvm_component_utils_begin(${0:type})
`uvm_component_utils_end
    ]]),

    parse({ trig = "guard", priority = 2000, }, [[
`ifndef __${TM_FILENAME_BASE/(.*)/${1:/upper_case}/}__SV__
`define __${TM_FILENAME_BASE/(.*)/${1:/upper_case}/}__SV__

$0

`endif
    ]]),

    parse({ trig = "cast", priority = 2000, }, [[
if (!\$cast($1, $2)) begin
    ${3:`uvm_fatal("CAST", "failed to cast type of $2 to type of $1")}
end

$0
    ]]),

    parse({ trig = "ifdef", priority = 2000, }, [[
`ifdef $1
    $0
`endif
    ]]),

    parse({ trig = "ifndef", priority = 2000, }, [[
`ifndef $1
    $0
`endif
    ]]),

    parse({ trig = "ifdef else", priority = 2000, }, [[
`ifdef $1
    $2
`else
    $0
`endif
    ]]),

    parse({ trig = "ifndef else", priority = 2000, }, [[
`ifndef $1
    $2
`else
    $0
`endif
    ]]),

    postfix({ trig = "randomize", match_pattern = "[%w_]+[%.:]+$", priority = 2000 }, {
        ls.text_node("if (!"),
        ls.function_node(function(_, parent)
            return parent.snippet.env.POSTFIX_MATCH or ""
        end, {}),
        ls.text_node("randomize("),
        ls.insert_node(1),
        ls.text_node(") with {"),
        ls.text_node({ "", "    " }),
        ls.insert_node(0),
        ls.text_node({ "", "}) begin" }),
        ls.text_node({ "", "    " }),
        ls.insert_node(2, "`uvm_fatal(\"RANDOMIZE\", \"randomize fail\")"),
        ls.text_node({ "", "end" }),
    }),
}
