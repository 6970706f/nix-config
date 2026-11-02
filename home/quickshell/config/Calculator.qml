pragma Singleton

import Quickshell
import QtQuick

// The launcher's calculator: a small expression parser, so nothing typed is ever evaluated.
Singleton {
    id: calculator

    function isCalculationIntent(expression) {
        const query = String(expression || "").trim();
        if (query.length === 0 || !/^[0-9a-zA-Z_+\-*/%^().,\s]+$/.test(query))
            return false;
        return /[+*/%^()]|\s-\s|^-\s*\d/.test(query)
            || /^(sqrt|abs|round|floor|ceil|sin|cos|tan|log|ln|min|max|pow)\s*\(/i.test(query);
    }

    function tryCalculate(expression) {
        const query = String(expression || "").trim();
        if (!calculator.isCalculationIntent(query))
            return null;
        const tokens = [];
        let offset = 0;
        while (offset < query.length) {
            const rest = query.slice(offset);
            const space = rest.match(/^\s+/);
            if (space) {
                offset += space[0].length;
                continue;
            }
            const number = rest.match(/^(?:\d+(?:\.\d*)?|\.\d+)(?:[eE][+\-]?\d+)?/);
            if (number) {
                const value = Number(number[0]);
                if (!Number.isFinite(value))
                    return null;
                tokens.push({ type: "number", value: value });
                offset += number[0].length;
                continue;
            }
            const identifier = rest.match(/^[a-zA-Z]+/);
            if (identifier) {
                tokens.push({ type: "identifier", value: identifier[0].toLowerCase() });
                offset += identifier[0].length;
                continue;
            }
            const symbol = query[offset];
            if ("+-*/%^(),".includes(symbol)) {
                tokens.push({ type: "symbol", value: symbol });
                offset++;
                continue;
            }
            return null;
        }
        if (tokens.length === 0)
            return null;

        let index = 0;
        const peek = function() { return index < tokens.length ? tokens[index] : null; };
        const take = function() { return index < tokens.length ? tokens[index++] : null; };
        const expect = function(symbol) {
            const token = take();
            if (!token || token.type !== "symbol" || token.value !== symbol)
                throw new Error("Expected " + symbol);
        };
        function parseExpression() {
            let value = parseTerm();
            while (peek() && peek().type === "symbol"
                && (peek().value === "+" || peek().value === "-")) {
                const operator = take().value;
                const right = parseTerm();
                value = operator === "+" ? value + right : value - right;
            }
            return value;
        }
        function parseTerm() {
            let value = parseUnary();
            while (peek() && peek().type === "symbol"
                && ["*", "/", "%"].indexOf(peek().value) >= 0) {
                const operator = take().value;
                const right = parseUnary();
                if ((operator === "/" || operator === "%") && right === 0)
                    throw new Error("Division by zero");
                if (operator === "*") value *= right;
                else if (operator === "/") value /= right;
                else value %= right;
            }
            return value;
        }
        function parseUnary() {
            if (peek() && peek().type === "symbol" && peek().value === "+") {
                take();
                return parseUnary();
            }
            if (peek() && peek().type === "symbol" && peek().value === "-") {
                take();
                return -parseUnary();
            }
            return parsePower();
        }
        function parsePower() {
            let value = parsePrimary();
            if (peek() && peek().type === "symbol" && peek().value === "^") {
                take();
                value = Math.pow(value, parseUnary());
            }
            return value;
        }
        function parsePrimary() {
            const token = take();
            if (!token)
                throw new Error("Unexpected end of expression");
            if (token.type === "number")
                return token.value;
            if (token.type === "symbol" && token.value === "(") {
                const value = parseExpression();
                expect(")");
                return value;
            }
            if (token.type !== "identifier")
                throw new Error("Expected a number or function");

            const name = token.value;
            if (name === "pi") return Math.PI;
            if (name === "e") return Math.E;
            expect("(");
            const args = [];
            if (!(peek() && peek().type === "symbol" && peek().value === ")")) {
                args.push(parseExpression());
                while (peek() && peek().type === "symbol" && peek().value === ",") {
                    take();
                    args.push(parseExpression());
                }
            }
            expect(")");
            if (["sqrt", "abs", "round", "floor", "ceil", "sin", "cos", "tan", "log", "ln"].indexOf(name) >= 0 && args.length !== 1)
                throw new Error("Wrong number of function arguments");
            if (["min", "max"].indexOf(name) >= 0 && args.length < 1)
                throw new Error("Wrong number of function arguments");
            if (name === "sqrt") return Math.sqrt(args[0]);
            if (name === "abs") return Math.abs(args[0]);
            if (name === "round") return Math.round(args[0]);
            if (name === "floor") return Math.floor(args[0]);
            if (name === "ceil") return Math.ceil(args[0]);
            if (name === "sin") return Math.sin(args[0]);
            if (name === "cos") return Math.cos(args[0]);
            if (name === "tan") return Math.tan(args[0]);
            if (name === "log") return Math.log10(args[0]);
            if (name === "ln") return Math.log(args[0]);
            if (name === "min") return Math.min.apply(Math, args);
            if (name === "max") return Math.max.apply(Math, args);
            if (name === "pow" && args.length === 2) return Math.pow(args[0], args[1]);
            throw new Error("Unknown or unsupported function: " + name);
        }

        try {
            const result = parseExpression();
            if (index !== tokens.length || !Number.isFinite(result))
                return null;
            return result;
        } catch (error) {
            return null;
        }
    }

    function formatNumber(value) {
        if (!Number.isFinite(value))
            return "Invalid result";
        if (Math.abs(value - Math.round(value)) < 1e-10)
            return String(Math.round(value));
        return String(Number(value.toPrecision(12)));
    }
}
