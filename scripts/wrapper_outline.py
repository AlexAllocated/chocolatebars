"""The torn foil contour shared by the Blender sleeve and the mirrored keyboard end."""

import math

PEPPERMINT_FREQUENCY = (1.65, 1.10)


def keyboard_paper_edge(lip):
    # The colored paper stops here. The remaining strip up to the lip is silver foil.
    return [(x-.103-.025*math.sin(i*1.3),y) for i,(x,y) in enumerate(lip)]


def keyboard_lip(top,bottom,first_key):
    edge_x=first_key-.32
    # The first stretch runs in the gap between the hidden chocolate square
    # and the number key. Below it the tear exposes part of each staggered square.
    contour=[(0,.285),(.17,.296),(.31,.278),(.49,.300),(.66,.285),
             (.82,.298),(1.02,.282),(1.12,.295),(1.22,.260),(1.31,.272),
             (1.35,.249),(1.48,.389),(1.53,.368),(1.63,.481),(1.78,.527),
             (1.84,.480),(1.96,.508),(2.11,.518),(2.21,.617),(2.26,.591),
             (2.40,.732),(2.51,.704),(2.68,.758),(2.76,.717),(2.90,.767),
             (3.09,.764),(3.19,.874),(3.24,.851),(3.36,1.033),(3.42,1.005),
             (3.55,1.181),(3.61,1.153),(3.75,1.272),(3.84,1.237),
             (3.98,1.273),(4.11,1.244),(bottom-top,1.267)]
    return [(edge_x+dx,top+y) for y,dx in contour]
