def apply(net, percent):
    return net - net * percent // 100
