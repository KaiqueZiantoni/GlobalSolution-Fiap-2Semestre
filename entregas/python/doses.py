"""Doses do dia: gerar as doses, registrar "tomei", marcar "não tomou", listar sem registro e escalonar.

Regras do produto que valem aqui:
- toda dose nasce SEM_REGISTRO;
- dose sem confirmação se chama "sem registro" (nunca "não tomou" nem "esqueceu");
- NAO_TOMOU só existe quando o paciente ou o cuidador informa isso.
"""
import dados
import pacientes

# Escalonamento: até 30 min de atraso aguarda; de 30 a 90 min, segundo lembrete; a partir de 90 min, aviso ao cuidador
MINUTOS_SEGUNDO_LEMBRETE = 30
MINUTOS_AVISO_CUIDADOR = 90


def gerar_doses_do_dia(posologias, doses, data_iso):
    """Monta as doses de uma data a partir das posologias ativas, sem repetir doses que já existem.

    Recebe: a lista de posologias, a lista de doses já existentes e a data AAAA-MM-DD.
    Devolve: a lista das doses novas (ainda não acrescentadas à lista de doses).
    """
    existentes = set()
    for dose in doses:
        if dose["data"] == data_iso:
            existentes.add((dose["id_posologia"], dose["periodo"]))

    novas = []
    proximo = dados.proximo_id(doses)
    for posologia in posologias:
        if not pacientes.posologia_ativa(posologia, data_iso):
            continue
        for periodo in posologia["periodos"]:
            if (posologia["id"], periodo) in existentes:
                continue
            novas.append({
                "id": proximo,
                "id_posologia": posologia["id"],
                "id_paciente": posologia["id_paciente"],
                "data": data_iso,
                "periodo": periodo,
                "hora_prevista": dados.HORARIO_PERIODO[periodo],
                "status": "SEM_REGISTRO",
                "hora_registro": None,
                "confirmado_por": None,
                "escalonamento": None,
            })
            proximo += 1
    return novas


def listar_sem_registro(doses, data_iso):
    """Recebe a lista de doses e uma data; devolve as doses dessa data que estão sem registro."""
    pendentes = []
    for dose in doses:
        if dose["data"] == data_iso and dose["status"] == "SEM_REGISTRO":
            pendentes.append(dose)
    return pendentes


def doses_do_paciente(doses, id_paciente, data_iso):
    """Recebe a lista de doses, o id do paciente e uma data; devolve as doses dele nessa data."""
    encontradas = []
    for dose in doses:
        if dose["id_paciente"] == id_paciente and dose["data"] == data_iso:
            encontradas.append(dose)
    return encontradas


def registrar_tomei(dose, hora, quem):
    """Marca a dose como tomada.

    Recebe: a dose, a hora do registro (HH:MM) e quem confirmou (PACIENTE ou CUIDADOR).
    Devolve: a própria dose, já alterada.
    """
    dose["status"] = "REGISTRADO"
    dose["hora_registro"] = hora
    dose["confirmado_por"] = quem
    return dose


def marcar_nao_tomou(dose, hora, quem):
    """Marca que o paciente ou o cuidador informou que a dose não foi tomada.

    Recebe: a dose, a hora da informação (HH:MM) e quem informou (PACIENTE ou CUIDADOR).
    Devolve: a própria dose, já alterada.
    """
    dose["status"] = "NAO_TOMOU"
    dose["hora_registro"] = hora
    dose["confirmado_por"] = quem
    return dose


def estagio_escalonamento(minutos_atraso):
    """Recebe o atraso em minutos e devolve o próximo passo: AGUARDAR, SEGUNDO_LEMBRETE ou AVISAR_CUIDADOR."""
    if minutos_atraso < MINUTOS_SEGUNDO_LEMBRETE:
        return "AGUARDAR"
    elif minutos_atraso < MINUTOS_AVISO_CUIDADOR:
        return "SEGUNDO_LEMBRETE"
    else:
        return "AVISAR_CUIDADOR"


def calcular_atraso(dose, hora_atual):
    """Recebe uma dose e a hora atual (HH:MM); devolve o atraso em minutos (negativo se ainda não chegou a hora)."""
    return dados.minutos_do_dia(hora_atual) - dados.minutos_do_dia(dose["hora_prevista"])


def descrever_status(dose):
    """Recebe uma dose e devolve o status em texto para mostrar na tela."""
    if dose["status"] == "REGISTRADO":
        quem = "paciente" if dose["confirmado_por"] == "PACIENTE" else "cuidador"
        return f"tomei · {dose['hora_registro']} ({quem})"
    elif dose["status"] == "NAO_TOMOU":
        return f"não tomou · informado às {dose['hora_registro']}"
    else:
        return "sem registro"


def linha_da_dose(dose, banco):
    """Recebe uma dose e o banco de dados; devolve uma linha de texto com paciente, remédio e horário."""
    paciente = dados.buscar_por_id(banco["pacientes"], dose["id_paciente"])
    posologia = dados.buscar_por_id(banco["posologias"], dose["id_posologia"])
    remedio = pacientes.nome_do_remedio(banco["medicamentos"], posologia)
    periodo = dados.NOME_PERIODO[dose["periodo"]]
    return f"{dose['id']:>5}  {dose['hora_prevista']} {periodo:<7} {paciente['nome']:<28} {remedio}"


# ---------------------------------------------------------------- telas

def tela_gerar_doses(banco):
    """Gera as doses de uma data (padrão: hoje) e grava depois da confirmação.

    Recebe: o banco de dados em memória (a lista de doses é alterada).
    Devolve: o número de doses criadas.
    """
    data_iso = dados.ler_data("Data das doses", dados.hoje())
    novas = gerar_doses_do_dia(banco["posologias"], banco["doses"], data_iso)
    if not novas:
        print(f"As doses de {dados.data_br(data_iso)} já foram geradas. Nada a fazer.")
        return 0
    print(f"\nSerão criadas {len(novas)} doses para {dados.data_br(data_iso)}, todas com status sem registro:")
    for dose in novas:
        print(linha_da_dose(dose, banco))
    if not dados.confirmar("Confirmar e gravar?"):
        print("Nada foi gravado.")
        return 0
    banco["doses"].extend(novas)
    dados.salvar_json("doses", banco["doses"])
    print(f"{len(novas)} doses gravadas em dados/doses.json.")
    return len(novas)


def tela_mudar_status(banco, novo_status):
    """Registra "tomei" ou marca "não tomou" em uma dose sem registro de um paciente.

    Recebe: o banco de dados em memória e o novo status (REGISTRADO ou NAO_TOMOU).
    Devolve: True se gravou, False se cancelou.
    """
    paciente = pacientes.escolher_paciente(banco["pacientes"], banco["cuidadores"])
    if paciente is None:
        return False
    data_iso = dados.ler_data("Data da dose", dados.hoje())

    pendentes = []
    print(f"\nDoses de {paciente['nome']} em {dados.data_br(data_iso)}:")
    for dose in doses_do_paciente(banco["doses"], paciente["id"], data_iso):
        print(f"{linha_da_dose(dose, banco):<75} {descrever_status(dose)}")
        if dose["status"] == "SEM_REGISTRO":
            pendentes.append(dose["id"])
    if not pendentes:
        print("Nenhuma dose sem registro nessa data. Se as doses ainda não existem, use 'Gerar as doses de hoje'.")
        return False

    numero = dados.ler_inteiro("Número da dose (0 = voltar): ", 0, 999999)
    while numero != 0 and numero not in pendentes:
        print("  Escolha uma das doses sem registro mostradas acima.")
        numero = dados.ler_inteiro("Número da dose (0 = voltar): ", 0, 999999)
    if numero == 0:
        return False
    dose = dados.buscar_por_id(banco["doses"], numero)

    quem = dados.escolher_valor("Quem está informando?", dados.QUEM_CONFIRMOU)
    hora = dados.ler_hora("Hora")
    acao = "Registrar TOMEI" if novo_status == "REGISTRADO" else "Marcar NÃO TOMOU"
    if not dados.confirmar(f"{acao} na dose {numero}, informado por {quem.lower()} às {hora}?"):
        print("Nada foi gravado.")
        return False

    match novo_status:
        case "REGISTRADO":
            registrar_tomei(dose, hora, quem)
        case "NAO_TOMOU":
            marcar_nao_tomou(dose, hora, quem)
    dados.salvar_json("doses", banco["doses"])
    print(f"Dose {numero} gravada: {descrever_status(dose)}.")
    return True


def tela_listar_sem_registro(banco):
    """Lista as doses sem registro de uma data. Recebe o banco de dados em memória; não devolve nada."""
    data_iso = dados.ler_data("Data", dados.hoje())
    pendentes = listar_sem_registro(banco["doses"], data_iso)
    if not pendentes:
        print(f"Nenhuma dose sem registro em {dados.data_br(data_iso)}.")
        return
    print(f"\nDoses sem registro em {dados.data_br(data_iso)}:")
    print(f"{'Nº':>5}  {'Hora':<13} {'Paciente':<28} Remédio")
    for dose in pendentes:
        print(linha_da_dose(dose, banco))
    print(f"\nTotal: {len(pendentes)} doses sem registro.")


def tela_escalonamento(banco):
    """Aplica o escalonamento às doses sem registro de uma data, conforme a hora informada.

    Recebe: o banco de dados em memória (o campo escalonamento das doses é atualizado).
    Devolve: um dicionário com quantas doses ficaram em cada estágio.
    """
    print("Dica: informe uma hora para simular. Ex.: dose das 08:00 às 08:20 aguarda, às 08:45 ganha")
    print("segundo lembrete e às 09:40 gera aviso ao cuidador.")
    data_iso = dados.ler_data("Data das doses", dados.hoje())
    hora_atual = dados.ler_hora("Hora atual")
    id_paciente = dados.ler_inteiro("Número do paciente (0 = todos os pacientes): ", 0, 9999)
    while id_paciente != 0 and dados.buscar_por_id(banco["pacientes"], id_paciente) is None:
        print(f"  Não existe paciente com o número {id_paciente}.")
        id_paciente = dados.ler_inteiro("Número do paciente (0 = todos os pacientes): ", 0, 9999)
    contagem = {"AGUARDAR": 0, "SEGUNDO_LEMBRETE": 0, "AVISAR_CUIDADOR": 0, "AINDA_NAO_VENCEU": 0}

    pendentes = []
    for dose in listar_sem_registro(banco["doses"], data_iso):
        if id_paciente == 0 or dose["id_paciente"] == id_paciente:
            pendentes.append(dose)
    if not pendentes:
        print(f"Nenhuma dose sem registro em {dados.data_br(data_iso)}.")
        return contagem

    print(f"\nEscalonamento às {hora_atual} de {dados.data_br(data_iso)}:")
    for dose in pendentes:
        atraso = calcular_atraso(dose, hora_atual)
        if atraso < 0:
            contagem["AINDA_NAO_VENCEU"] += 1
            continue
        estagio = estagio_escalonamento(atraso)
        contagem[estagio] += 1
        dose["escalonamento"] = estagio

        paciente = dados.buscar_por_id(banco["pacientes"], dose["id_paciente"])
        posologia = dados.buscar_por_id(banco["posologias"], dose["id_posologia"])
        remedio = pacientes.nome_do_remedio(banco["medicamentos"], posologia)
        primeiro_nome = paciente["nome"].split()[0]
        print(f"\n  Dose {dose['id']} · {paciente['nome']} · {remedio} das {dose['hora_prevista']} · {atraso} min sem registro")
        match estagio:
            case "AGUARDAR":
                print("    Aguardando. Ainda dentro dos 30 minutos.")
            case "SEGUNDO_LEMBRETE":
                print(f"    Segundo lembrete enviado para {primeiro_nome}: \"Hora do remédio {remedio}. Já tomou? Toque em Tomei.\"")
            case "AVISAR_CUIDADOR":
                if paciente["id_cuidador"] is None:
                    print(f"    {primeiro_nome} não tem cuidador cadastrado. O app continua lembrando o paciente.")
                else:
                    cuidador = dados.buscar_por_id(banco["cuidadores"], paciente["id_cuidador"])
                    print(f"    Aviso ao cuidador {cuidador['nome']} ({cuidador['parentesco']}, {cuidador['telefone']}):")
                    print(f"    \"A dose de {remedio} das {dose['hora_prevista']} de {primeiro_nome} está sem registro há {atraso} min.\"")

    print(f"\nResumo: {contagem['AGUARDAR']} aguardando · {contagem['SEGUNDO_LEMBRETE']} com segundo lembrete · "
          f"{contagem['AVISAR_CUIDADOR']} com aviso ao cuidador · {contagem['AINDA_NAO_VENCEU']} ainda no horário.")
    dados.salvar_json("doses", banco["doses"])
    return contagem
