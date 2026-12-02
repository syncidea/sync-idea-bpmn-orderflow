#!/usr/bin/env python3
"""Check the published OrderFlow BPMN/DMN interface without starting Camunda."""
from __future__ import annotations

import argparse
from pathlib import Path
import sys
import xml.etree.ElementTree as ET


NAMESPACES = {
    "bpmn": "http://www.omg.org/spec/BPMN/20100524/MODEL",
    "zeebe": "http://camunda.org/schema/zeebe/1.0",
    "dmn": "https://www.omg.org/spec/DMN/20191111/MODEL/",
}
MODEL_DIRECTORY = Path(__file__).resolve().parents[1] / "decisions/part-04"
PROCESS_ID = "OrderFlow_FulfillmentAfterPayment"
TASK_ID = "Task_DetermineFulfillmentRoute"
DECISION_ID = "OrderFlow_FulfillmentRoute"
ROUTE_VARIABLE = "fulfillmentRoute"
INPUTS = {"pickupRequested": "boolean", "deliveryZone": "string"}
ROUTE_LITERALS = {'"PICKUP"', '"LOCAL_COURIER"', '"STANDARD_SHIPMENT"', '"MANUAL_REVIEW"'}


class ContractError(ValueError):
    """A model is missing or diverges from the contract."""


def find_one(parent: ET.Element, path: str, description: str) -> ET.Element:
    matches = parent.findall(path, NAMESPACES)
    if len(matches) != 1:
        raise ContractError(f"{description}: expected one element, found {len(matches)}")
    return matches[0]


def read_model(path: Path, namespace: str) -> ET.Element:
    try:
        model = ET.parse(path).getroot()
    except (ET.ParseError, OSError) as error:
        raise ContractError(f"{path.name}: {error}") from error
    if model.tag != f"{{{NAMESPACES[namespace]}}}definitions":
        raise ContractError(f"{path.name}: expected {namespace}:definitions")
    return model


def check_called_decision(bpmn: ET.Element) -> None:
    process = find_one(bpmn, f"bpmn:process[@id='{PROCESS_ID}']", PROCESS_ID)
    task = find_one(process, f"bpmn:businessRuleTask[@id='{TASK_ID}']", TASK_ID)
    call = find_one(task, "bpmn:extensionElements/zeebe:calledDecision", f"{TASK_ID} calledDecision")
    expected = {"decisionId": DECISION_ID, "bindingType": "deployment", "resultVariable": ROUTE_VARIABLE}
    for attribute, value in expected.items():
        actual = call.get(attribute, "(missing)")
        if actual != value:
            raise ContractError(f"{TASK_ID}.{attribute}: expected {value!r}, found {actual!r}")


def check_decision_table(dmn: ET.Element) -> None:
    decision = find_one(dmn, f"dmn:decision[@id='{DECISION_ID}']", DECISION_ID)
    table = find_one(decision, "dmn:decisionTable", f"{DECISION_ID} decision table")
    policy = table.get("hitPolicy", "UNIQUE")
    if policy != "UNIQUE":
        raise ContractError(f"{DECISION_ID}.hitPolicy: expected 'UNIQUE', found {policy!r}")

    columns = table.findall("dmn:input", NAMESPACES)
    expressions = [find_one(column, "dmn:inputExpression", "DMN input expression") for column in columns]
    inputs = {
        expression.findtext("dmn:text", default="", namespaces=NAMESPACES).strip(): expression.get("typeRef")
        for expression in expressions
    }
    if inputs != INPUTS or len(expressions) != len(INPUTS):
        raise ContractError(f"{DECISION_ID} inputs: expected {INPUTS!r}, found {inputs!r} in {len(columns)} columns")

    output = find_one(table, "dmn:output", f"{DECISION_ID} output")
    name, output_type = output.get("name"), output.get("typeRef")
    if (name, output_type) != (ROUTE_VARIABLE, "string"):
        raise ContractError(f"{DECISION_ID} output: expected {ROUTE_VARIABLE}:string, found {name}:{output_type}")
    rules = table.findall("dmn:rule", NAMESPACES)
    if not rules:
        raise ContractError(f"{DECISION_ID}: expected at least one rule")
    for rule in rules:
        rule_id = rule.get("id", "(unnamed)")
        entry = find_one(rule, "dmn:outputEntry", f"{rule_id} output")
        literal = entry.findtext("dmn:text", default="", namespaces=NAMESPACES).strip()
        if literal not in ROUTE_LITERALS:
            raise ContractError(f"{rule_id} output: unsupported fulfillmentRoute {literal!r}")


def main() -> int:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model-directory", type=Path, default=MODEL_DIRECTORY, help="Directory with the BPMN and DMN pair")
    model_directory = parser.parse_args().model_directory
    try:
        check_called_decision(read_model(model_directory / "fulfillment-after-payment.bpmn", "bpmn"))
        check_decision_table(read_model(model_directory / "fulfillment-route.dmn", "dmn"))
    except ContractError as error:
        print(f"FAIL: {error}", file=sys.stderr)
        return 1
    print(f"PASS: {PROCESS_ID} and {DECISION_ID} fulfillment contract")
    return 0


if __name__ == "__main__":
    sys.exit(main())
